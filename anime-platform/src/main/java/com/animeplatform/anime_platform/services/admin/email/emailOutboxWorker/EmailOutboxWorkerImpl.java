package com.animeplatform.anime_platform.services.admin.email.emailOutboxWorker;

import com.animeplatform.anime_platform.dtos.admin.email.RenderedEmail;
import com.animeplatform.anime_platform.models.AdminPasswordResetToken;
import com.animeplatform.anime_platform.models.AdminUser;
import com.animeplatform.anime_platform.models.EmailOutbox;
import com.animeplatform.anime_platform.models.enums.EmailStatus;
import com.animeplatform.anime_platform.repositories.AdminPasswordResetTokenRepository;
import com.animeplatform.anime_platform.repositories.AdminUserRepository;
import com.animeplatform.anime_platform.repositories.EmailOutboxRepository;
import com.animeplatform.anime_platform.services.admin.email.emailSender.EmailSender;
import com.animeplatform.anime_platform.services.admin.email.emailOutbox.EmailOutboxService;
import com.animeplatform.anime_platform.services.admin.password.passwordService.PasswordService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

import java.time.OffsetDateTime;
@Slf4j
@Service
@RequiredArgsConstructor
public class EmailOutboxWorkerImpl implements EmailOutboxWorker {

    private final EmailOutboxRepository outboxRepository;
    private final AdminPasswordResetTokenRepository resetTokenRepository;
    private final AdminUserRepository adminUserRepository;
    private final EmailSender emailSender;
    private final PasswordService passwordService;
    private final JsonMapper jsonMapper = JsonMapper.builder().build();

    @Value("${app.public-url:http://localhost:4000}")
    private String publicUrl;

    @Transactional
    @Override
    public void processDue() {
        var batch = outboxRepository.findDueForUpdate(10);
        for (EmailOutbox email : batch) {
            processOne(email);
        }
    }

    private void processOne(EmailOutbox email) {
        email.setStatus(EmailStatus.PROCESSING);
        email.setAttempts(email.getAttempts() + 1);
        outboxRepository.save(email);

        try {
            RenderedEmail rendered = render(email);
            if (rendered == null) {
                email.setStatus(EmailStatus.CANCELLED);
                email.setLastError("El contenido ya no es válido o el destinatario está inactivo");
                outboxRepository.save(email);
                return;
            }

            emailSender.send(email.getRecipient(), rendered.subject(), rendered.html());
            email.setStatus(EmailStatus.SENT);
            email.setSentAt(OffsetDateTime.now());
            email.setLastError(null);
            outboxRepository.save(email);
        } catch (Exception ex) {
            String message = ex.getMessage() == null ? ex.getClass().getSimpleName() : ex.getMessage();
            email.setLastError(message.length() > 990 ? message.substring(0, 990) : message);
            if (email.getAttempts() >= MAX_ATTEMPTS) {
                email.setStatus(EmailStatus.CANCELLED);
            } else {
                email.setStatus(EmailStatus.FAILED);
                long delayMinutes = Math.min(60, 1L << Math.min(email.getAttempts(), 6));
                email.setNextAttemptAt(OffsetDateTime.now().plusMinutes(delayMinutes));
            }
            outboxRepository.save(email);
            log.warn("Fallo al procesar el correo {} (intento {}): {}", email.getId(), email.getAttempts(), message);
        }
    }

    private RenderedEmail render(EmailOutbox email) {
        JsonNode payload = email.getPayload() == null || email.getPayload().isBlank()
                ? jsonMapper.createObjectNode()
                : jsonMapper.readTree(email.getPayload());

        return switch (email.getKind()) {
            case EmailOutboxService.KIND_PASSWORD_RESET -> renderPasswordReset(email, payload);
            case EmailOutboxService.KIND_WELCOME -> renderWelcome(payload);
            case EmailOutboxService.KIND_PASSWORD_CHANGED -> renderPasswordChanged(payload);
            default -> null;
        };
    }

    private RenderedEmail renderPasswordReset(EmailOutbox email, JsonNode payload) {
        if (!payload.has("tokenId")) {
            return null;
        }
        long tokenId = payload.get("tokenId").asLong();
        AdminPasswordResetToken token = resetTokenRepository.findById(tokenId).orElse(null);
        if (token == null || token.getUsedAt() != null) {
            return null;
        }
        AdminUser admin = token.getAdminUser();
        if (admin == null || !admin.isActive() || admin.isSuperAdmin()) {
            return null;
        }

        String rawToken = passwordService.randomToken();
        token.setTokenHash(passwordService.sha256Hex(rawToken));
        token.setExpiresAt(OffsetDateTime.now().plusMinutes(10));
        resetTokenRepository.save(token);

        String link = publicUrl.replaceAll("/+$", "")
                + "/admin/reset-password?token=" + rawToken;

        String html = layout(
                "Restablece tu contraseña",
                """
                        <p>Hola %s,</p>
                        <p>Hemos recibido una solicitud para restablecer la contraseña de tu cuenta de administrador.</p>
                        <p><a class="button" href="%s">Elegir una contraseña nueva</a></p>
                        <p>El enlace caduca en <strong>10 minutos</strong> y solo puede usarse una vez.</p>
                        <p>Si no has solicitado el cambio, puedes ignorar este mensaje. Tu contraseña actual sigue siendo válida.</p>
                        """.formatted(escape(displayName(admin)), link)
        );

        return new RenderedEmail(email.getSubject(), html);
    }

    private RenderedEmail renderWelcome(JsonNode payload) {
        if (!payload.has("adminId")) {
            return null;
        }
        AdminUser admin = adminUserRepository.findById(payload.get("adminId").asLong()).orElse(null);
        if (admin == null || !admin.isActive()) {
            return null;
        }

        String html = layout(
                "Bienvenido al panel de AnimeDB",
                """
                        <p>Hola %s,</p>
                        <p>Se ha creado una cuenta de administrador para ti con el usuario <strong>%s</strong> y el rol <strong>%s</strong>.</p>
                        <p>La contraseña te la ha entregado el administrador que creó la cuenta. Por seguridad, no se incluye en este correo.</p>
                        <p>Puedes cambiarla cuando quieras desde el panel, en la sección de tu cuenta.</p>
                        <p><a class="button" href="%s/admin/login">Entrar en AnimeDB</a></p>
                        """.formatted(
                        escape(displayName(admin)),
                        escape(admin.getUsername()),
                        escape(admin.getRole().getName()),
                        publicUrl.replaceAll("/+$", "")
                )
        );

        return new RenderedEmail("Tu cuenta de administrador de AnimeDB", html);
    }

    private RenderedEmail renderPasswordChanged(JsonNode payload) {
        if (!payload.has("adminId")) {
            return null;
        }
        AdminUser admin = adminUserRepository.findById(payload.get("adminId").asLong()).orElse(null);
        if (admin == null) {
            return null;
        }

        String html = layout(
                "Tu contraseña ha cambiado",
                """
                        <p>Hola %s,</p>
                        <p>La contraseña de tu cuenta de administrador <strong>%s</strong> se ha cambiado correctamente.</p>
                        <p>Si no has sido tú, contacta con el superadministrador lo antes posible.</p>
                        """.formatted(escape(displayName(admin)), escape(admin.getUsername()))
        );

        return new RenderedEmail("Tu contraseña de AnimeDB ha cambiado", html);
    }

    private String layout(String title, String content) {
        return """
                <!doctype html>
                <html lang="es">
                <head>
                  <meta charset="utf-8">
                  <meta name="viewport" content="width=device-width,initial-scale=1">
                  <style>
                    body{margin:0;padding:0;background:#0b1015;color:#dbe4ee;font-family:Segoe UI,Roboto,Helvetica,Arial,sans-serif}
                    .wrap{max-width:560px;margin:0 auto;padding:32px 20px}
                    .card{background:#121921;border:1px solid #24303d;border-radius:12px;padding:28px}
                    h1{font-size:22px;margin:0 0 18px;color:#f4f8fc}
                    p{line-height:1.65;margin:0 0 14px;color:#b7c4d2}
                    .button{display:inline-block;margin:8px 0 18px;padding:11px 18px;border-radius:8px;background:#5eead4;color:#06201c;font-weight:700;text-decoration:none}
                    .footer{margin-top:18px;font-size:12px;color:#748396;text-align:center}
                    code{background:#1b2530;padding:2px 5px;border-radius:4px;color:#e2e8f0}
                  </style>
                </head>
                <body>
                  <div class="wrap">
                    <div class="card">
                      <h1>%s</h1>
                      %s
                    </div>
                    <div class="footer">AnimeDB · correo automático, no respondas a este mensaje.</div>
                  </div>
                </body>
                </html>
                """.formatted(escape(title), content);
    }

    private String displayName(AdminUser admin) {
        return admin.getDisplayName() == null || admin.getDisplayName().isBlank()
                ? admin.getUsername()
                : admin.getDisplayName();
    }

    private String escape(String value) {
        if (value == null) {
            return "";
        }
        return value
                .replace("&", "&amp;")
                .replace("<", "&lt;")
                .replace(">", "&gt;")
                .replace("\"", "&quot;");
    }
}
