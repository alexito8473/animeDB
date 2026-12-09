package com.animeplatform.anime_platform.services.admin.password.passwordReset;

import com.animeplatform.anime_platform.config.exceptions.BadRequestException;
import com.animeplatform.anime_platform.models.AdminPasswordResetRequest;
import com.animeplatform.anime_platform.models.AdminPasswordResetToken;
import com.animeplatform.anime_platform.models.AdminUser;
import com.animeplatform.anime_platform.repositories.AdminPasswordResetRequestRepository;
import com.animeplatform.anime_platform.repositories.AdminPasswordResetTokenRepository;
import com.animeplatform.anime_platform.repositories.AdminUserRepository;
import com.animeplatform.anime_platform.services.admin.sessionInvalidation.SessionInvalidationService;
import com.animeplatform.anime_platform.services.admin.audit.AuditService;
import com.animeplatform.anime_platform.services.admin.email.emailOutbox.EmailOutboxService;
import com.animeplatform.anime_platform.services.admin.password.passwordService.PasswordService;
import com.animeplatform.anime_platform.services.admin.rateLimit.RateLimitService;
import com.animeplatform.anime_platform.utils.constants.AuditActions;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Duration;
import java.time.OffsetDateTime;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;

@Service
@RequiredArgsConstructor
public class PasswordResetServiceImpl implements PasswordResetService {

    private final AdminUserRepository adminUserRepository;
    private final AdminPasswordResetTokenRepository tokenRepository;
    private final AdminPasswordResetRequestRepository requestRepository;
    private final PasswordService passwordService;
    private final EmailOutboxService emailOutboxService;
    private final RateLimitService rateLimitService;
    private final SessionInvalidationService sessionInvalidationService;
    private final AuditService auditService;

    /**
     * Responde siempre igual, exista o no la cuenta. Los límites se aplican
     * antes de crear el token y se registran para auditoría.
     */
    @Transactional
    @Override
    public void requestReset(String email, String ipAddress) {
        String normalizedEmail = email == null ? "" : email.trim().toLowerCase(Locale.ROOT);
        String ip = ipAddress == null || ipAddress.isBlank() ? "unknown" : ipAddress;
        OffsetDateTime now = OffsetDateTime.now();

        Optional<AdminUser> adminOptional = adminUserRepository.findByEmailIgnoreCase(normalizedEmail)
                .filter(AdminUser::isActive)
                .filter(admin -> !admin.isSuperAdmin());

        AdminUser admin = adminOptional.orElse(null);

        if (!rateLimitService.tryAcquire("reset:ip:" + ip, IP_DAILY_LIMIT, Duration.ofHours(24))) {
            auditService.record(
                    null,
                    AuditActions.PASSWORD_RESET_RATE_LIMITED,
                    "ADMIN_USER",
                    admin == null ? null : String.valueOf(admin.getId()),
                    Map.of("reason", "límite por IP", "ip", ip)
            );
            return;
        }

        if (admin != null) {
            Optional<AdminPasswordResetRequest> last = requestRepository
                    .findFirstByAdminUserIdOrderByRequestedAtDesc(admin.getId());

            if (last.isPresent()
                    && last.get().getRequestedAt() != null
                    && last.get().getRequestedAt().isAfter(now.minusSeconds(MIN_SECONDS_BETWEEN_REQUESTS))) {
                auditService.record(
                        null,
                        AuditActions.PASSWORD_RESET_RATE_LIMITED,
                        "ADMIN_USER",
                        String.valueOf(admin.getId()),
                        Map.of("reason", "espera de 60 segundos")
                );
                return;
            }

            long accountRequests = requestRepository.countByAdminUserIdAndRequestedAtAfter(
                    admin.getId(),
                    now.minusHours(24)
            );
            if (accountRequests >= ACCOUNT_DAILY_LIMIT) {
                auditService.record(
                        null,
                        AuditActions.PASSWORD_RESET_RATE_LIMITED,
                        "ADMIN_USER",
                        String.valueOf(admin.getId()),
                        Map.of("reason", "límite diario por cuenta", "count", accountRequests)
                );
                return;
            }
        }

        long ipRequests = requestRepository.countByIpAddressAndRequestedAtAfter(ip, now.minusHours(24));
        if (ipRequests >= IP_DAILY_LIMIT) {
            auditService.record(
                    null,
                    AuditActions.PASSWORD_RESET_RATE_LIMITED,
                    "ADMIN_USER",
                    admin == null ? null : String.valueOf(admin.getId()),
                    Map.of("reason", "límite diario por IP", "ip", ip)
            );
            return;
        }

        // Solo las solicitudes aceptadas cuentan para los límites diarios y para
        // la espera de 60 s. Los intentos bloqueados quedan en la auditoría y no
        // permiten que un tercero agote la cuota de la cuenta.
        saveRequest(admin, normalizedEmail, ip);

        if (admin == null) {
            // Respuesta genérica: no se revela si el correo existe.
            return;
        }

        tokenRepository.invalidateAllForAdmin(admin.getId(), now);

        AdminPasswordResetToken token = new AdminPasswordResetToken();
        token.setAdminUser(admin);
        token.setTokenHash(null);
        token.setExpiresAt(null);
        token = tokenRepository.save(token);

        emailOutboxService.enqueuePasswordReset(admin, token.getId());

        auditService.record(
                null,
                AuditActions.PASSWORD_RESET_REQUESTED,
                "ADMIN_USER",
                String.valueOf(admin.getId()),
                Map.of("email", normalizedEmail)
        );
    }

    @Transactional
    @Override
    public AdminUser resetPassword(String rawToken, String newPassword) {
        if (rawToken == null || rawToken.isBlank()) {
            throw new BadRequestException("El enlace no es válido");
        }

        String tokenHash = passwordService.sha256Hex(rawToken.trim());
        AdminPasswordResetToken token = tokenRepository.findByTokenHash(tokenHash)
                .orElseThrow(() -> new BadRequestException(
                        "El enlace no es válido o ha caducado. Solicita uno nuevo."
                ));

        OffsetDateTime now = OffsetDateTime.now();
        if (token.getUsedAt() != null) {
            throw new BadRequestException("Este enlace ya se ha usado. Solicita uno nuevo.");
        }
        if (token.getExpiresAt() == null || token.getExpiresAt().isBefore(now)) {
            throw new BadRequestException("El enlace ha caducado. Solicita uno nuevo.");
        }

        AdminUser admin = token.getAdminUser();
        if (admin == null || !admin.isActive()) {
            throw new BadRequestException("La cuenta no está disponible");
        }
        if (admin.isSuperAdmin()) {
            throw new BadRequestException("El superadministrador se recupera desde el archivo .confg");
        }

        passwordService.validate(newPassword, admin.getUsername(), admin.getEmail());
        if (passwordService.matches(newPassword, admin.getPasswordHash())) {
            throw new BadRequestException("La contraseña nueva debe ser distinta de la actual");
        }

        admin.setPasswordHash(passwordService.hash(newPassword));
        admin.setMustChangePassword(false);
        admin.setPasswordChangedAt(now);
        admin.setFailedLoginAttempts(0);
        admin.setLockedUntil(null);
        adminUserRepository.save(admin);

        token.setUsedAt(now);
        tokenRepository.save(token);
        tokenRepository.invalidateAllForAdmin(admin.getId(), now);

        sessionInvalidationService.invalidateAllFor(admin.getUsername(), null);
        emailOutboxService.enqueuePasswordChanged(admin);

        auditService.record(
                null,
                AuditActions.PASSWORD_RESET_COMPLETED,
                "ADMIN_USER",
                String.valueOf(admin.getId()),
                Map.of("username", admin.getUsername())
        );

        return admin;
    }

    private void saveRequest(AdminUser admin, String email, String ip) {
        AdminPasswordResetRequest request = new AdminPasswordResetRequest();
        request.setAdminUser(admin);
        request.setEmail(email);
        request.setIpAddress(ip);
        requestRepository.save(request);
    }
}