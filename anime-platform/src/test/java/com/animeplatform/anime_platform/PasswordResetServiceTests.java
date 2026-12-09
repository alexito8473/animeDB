package com.animeplatform.anime_platform;

import com.animeplatform.anime_platform.config.exceptions.BadRequestException;
import com.animeplatform.anime_platform.models.AdminPasswordResetToken;
import com.animeplatform.anime_platform.models.AdminUser;
import com.animeplatform.anime_platform.models.EmailOutbox;
import com.animeplatform.anime_platform.models.enums.EmailStatus;
import com.animeplatform.anime_platform.utils.constants.AuditActions;
import com.animeplatform.anime_platform.services.admin.email.emailOutbox.EmailOutboxService;
import com.animeplatform.anime_platform.services.admin.password.passwordReset.PasswordResetService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.TestPropertySource;

import java.time.OffsetDateTime;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

@TestPropertySource(properties =
        "spring.datasource.url=jdbc:h2:mem:password-reset-tests;MODE=PostgreSQL;DATABASE_TO_LOWER=TRUE;DB_CLOSE_DELAY=-1")
class PasswordResetServiceTests extends AdminTestSupport {

    @Autowired
    private PasswordResetService passwordResetService;

    @Test
    void requestResetIsGenericAndOnlyEmailsRealAdministrators() {
        AdminUser admin = createAdmin("editor1", "EDITOR", true, false);

        passwordResetService.requestReset(admin.getEmail(), uniqueIp());

        List<EmailOutbox> emails = emailOutboxRepository.findAll();
        assertThat(emails).hasSize(1);
        EmailOutbox email = emails.getFirst();
        assertThat(email.getKind()).isEqualTo(EmailOutboxService.KIND_PASSWORD_RESET);
        assertThat(email.getRecipient()).isEqualTo(admin.getEmail());
        assertThat(email.getStatus()).isEqualTo(EmailStatus.PENDING);
        assertThat(auditCount(AuditActions.PASSWORD_RESET_REQUESTED)).isEqualTo(1);

        passwordResetService.requestReset("nobody@example.test", uniqueIp());

        assertThat(emailOutboxRepository.count()).isEqualTo(1);
        assertThat(resetRequestRepository.count()).isEqualTo(2);
        assertThat(auditCount(AuditActions.PASSWORD_RESET_REQUESTED)).isEqualTo(1);
    }

    @Test
    void blockedRequestsDoNotConsumeTheAccountDailyQuota() {
        AdminUser admin = createAdmin("editor1", "EDITOR", true, false);
        String ip = uniqueIp();

        passwordResetService.requestReset(admin.getEmail(), ip);
        for (int i = 0; i < 3; i++) {
            passwordResetService.requestReset(admin.getEmail(), ip);
        }

        assertThat(resetRequestRepository.count()).isEqualTo(1);
        assertThat(auditCount(AuditActions.PASSWORD_RESET_RATE_LIMITED)).isEqualTo(3);

        // Los intentos bloqueados no cuentan: al pasar la espera de 60 s la
        // siguiente solicitud se acepta y no se ha agotado la cuota del día.
        jdbcTemplate.update(
                "update admin_password_reset_request set requested_at = ?",
                OffsetDateTime.now().minusMinutes(2)
        );
        passwordResetService.requestReset(admin.getEmail(), ip);

        assertThat(resetRequestRepository.count()).isEqualTo(2);
        assertThat(emailOutboxRepository.count()).isEqualTo(2);
    }

    @Test
    void accountDailyLimitBlocksNewEmailsWithoutLeakingWhetherTheAccountExists() {
        AdminUser admin = createAdmin("editor1", "EDITOR", true, false);
        OffsetDateTime old = OffsetDateTime.now().minusMinutes(5);

        for (int i = 0; i < 10; i++) {
            insertResetRequest(admin.getId(), admin.getEmail(), uniqueIp(), old.minusMinutes(i));
        }

        passwordResetService.requestReset(admin.getEmail(), uniqueIp());

        assertThat(emailOutboxRepository.count()).isZero();
        assertThat(resetRequestRepository.count()).isEqualTo(10);
        assertThat(auditCount(AuditActions.PASSWORD_RESET_RATE_LIMITED)).isEqualTo(1);
    }

    @Test
    void ipDailyLimitBlocksRequestsEvenForUnknownEmails() {
        String ip = uniqueIp();
        OffsetDateTime old = OffsetDateTime.now().minusMinutes(10);

        for (int i = 0; i < 20; i++) {
            insertResetRequest(null, "nobody" + i + "@example.test", ip, old.minusMinutes(i));
        }

        passwordResetService.requestReset("nobody@example.test", ip);

        assertThat(emailOutboxRepository.count()).isZero();
        assertThat(resetRequestRepository.count()).isEqualTo(20);
        assertThat(auditCount(AuditActions.PASSWORD_RESET_RATE_LIMITED)).isEqualTo(1);
    }

    @Test
    void resetPasswordConsumesOnlyOneTokenAndInvalidatesTheRest() {
        AdminUser admin = createAdmin("editor1", "EDITOR", true, false);
        AdminPasswordResetToken first = createResetToken(admin, "raw-token-1");
        AdminPasswordResetToken second = createResetToken(admin, "raw-token-2");

        AdminUser updated = passwordResetService.resetPassword("raw-token-1", NEW_PASSWORD);

        assertThat(passwordService.matches(NEW_PASSWORD, updated.getPasswordHash())).isTrue();
        assertThat(updated.isMustChangePassword()).isFalse();
        assertThat(updated.getFailedLoginAttempts()).isZero();
        assertThat(updated.getLockedUntil()).isNull();

        assertThat(resetTokenRepository.findById(first.getId()).orElseThrow().getUsedAt()).isNotNull();
        assertThat(resetTokenRepository.findById(second.getId()).orElseThrow().getUsedAt()).isNotNull();
        assertThat(auditCount(AuditActions.PASSWORD_RESET_COMPLETED)).isEqualTo(1);
        assertThat(emailOutboxRepository.findAll())
                .anySatisfy(email -> {
                    assertThat(email.getKind()).isEqualTo(EmailOutboxService.KIND_PASSWORD_CHANGED);
                    assertThat(email.getStatus()).isEqualTo(EmailStatus.PENDING);
                });

        assertThatThrownBy(() -> passwordResetService.resetPassword("raw-token-1", NEW_PASSWORD))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("ya se ha usado");
    }

    @Test
    void expiredTokenIsRejected() {
        AdminUser admin = createAdmin("editor1", "EDITOR", true, false);
        AdminPasswordResetToken token = createResetToken(admin, "expired-token");
        token.setExpiresAt(OffsetDateTime.now().minusSeconds(1));
        resetTokenRepository.save(token);

        assertThatThrownBy(() -> passwordResetService.resetPassword("expired-token", NEW_PASSWORD))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("caducado");

        assertThat(passwordService.matches(PASSWORD, reload(admin).getPasswordHash())).isTrue();
    }

    @Test
    void superAdminPasswordCannotBeResetByEmail() {
        AdminUser superAdmin = createAdmin("root", "SUPER_ADMIN", true, false);

        passwordResetService.requestReset(superAdmin.getEmail(), uniqueIp());
        assertThat(emailOutboxRepository.count()).isZero();

        createResetToken(superAdmin, "root-reset-token");

        assertThatThrownBy(() -> passwordResetService.resetPassword("root-reset-token", NEW_PASSWORD))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining(".confg");
    }
}
