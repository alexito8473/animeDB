package com.animeplatform.anime_platform;

import com.animeplatform.anime_platform.config.exceptions.BadRequestException;
import com.animeplatform.anime_platform.config.exceptions.TooManyRequestsException;
import com.animeplatform.anime_platform.config.exceptions.UnauthorizedException;
import com.animeplatform.anime_platform.dtos.admin.AdminSessionResponse;
import com.animeplatform.anime_platform.dtos.admin.BootstrapStatusResponse;
import com.animeplatform.anime_platform.dtos.admin.ChangePasswordRequest;
import com.animeplatform.anime_platform.dtos.admin.LoginRequest;
import com.animeplatform.anime_platform.dtos.admin.OneTimePasswordResponse;
import com.animeplatform.anime_platform.dtos.admin.RegisterPrimaryRequest;
import com.animeplatform.anime_platform.models.AdminPasswordResetToken;
import com.animeplatform.anime_platform.models.AdminUser;
import com.animeplatform.anime_platform.models.enums.EmailStatus;
import com.animeplatform.anime_platform.security.AdminPrincipal;
import com.animeplatform.anime_platform.services.admin.AdminConfigFileService;
import com.animeplatform.anime_platform.services.admin.AdminSettingsService;
import com.animeplatform.anime_platform.services.admin.AuditActions;
import com.animeplatform.anime_platform.services.admin.AuthService;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.security.core.context.SecurityContext;
import org.springframework.security.web.context.HttpSessionSecurityContextRepository;
import org.springframework.session.security.web.authentication.SpringSessionRememberMeServices;
import org.springframework.test.context.TestPropertySource;

import java.time.Duration;
import java.time.OffsetDateTime;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

@TestPropertySource(properties =
        "spring.datasource.url=jdbc:h2:mem:admin-service-tests;MODE=PostgreSQL;DATABASE_TO_LOWER=TRUE;DB_CLOSE_DELAY=-1")
class AdminAuthServiceTests extends AdminTestSupport {

    @Test
    void loginCreatesAnAuthenticatedSessionAndAuditsIt() {
        AdminUser admin = createAdmin("editor1", "EDITOR", true, false);
        MockHttpServletRequest request = request();

        AdminSessionResponse session = authService.login(
                new LoginRequest("editor1", PASSWORD, false),
                request,
                new MockHttpServletResponse()
        );

        assertThat(session.id()).isEqualTo(admin.getId());
        assertThat(session.username()).isEqualTo("editor1");
        assertThat(session.roleCode()).isEqualTo("EDITOR");
        assertThat(session.permissions()).contains("CONTENT_READ", "CONTENT_CREATE");
        assertThat(session.mustChangePassword()).isFalse();

        assertThat(request.getSession(false)).isNotNull();
        SecurityContext context = (SecurityContext) request.getSession(false)
                .getAttribute(HttpSessionSecurityContextRepository.SPRING_SECURITY_CONTEXT_KEY);
        assertThat(context).isNotNull();
        assertThat(context.getAuthentication().getPrincipal()).isInstanceOf(AdminPrincipal.class);

        assertThat(reload(admin).getLastLoginAt()).isNotNull();
        assertThat(auditCount(AuditActions.LOGIN_SUCCESS)).isEqualTo(1);
    }

    @Test
    void rememberMeExtendsTheSessionAndMarksTheCookieAsPersistent() {
        createAdmin("editorRemember", "EDITOR", true, false);
        MockHttpServletRequest request = request();

        AdminSessionResponse session = authService.login(
                new LoginRequest("editorRemember", PASSWORD, true),
                request,
                new MockHttpServletResponse()
        );

        assertThat(session.username()).isEqualTo("editorRemember");
        assertThat(request.getAttribute(SpringSessionRememberMeServices.REMEMBER_ME_LOGIN_ATTR)).isNotNull();
        assertThat(request.getSession(false).getMaxInactiveInterval())
                .isEqualTo((int) Duration.ofDays(30).toSeconds());
    }

    @Test
    void loginWithoutRememberMeKeepsTheSessionCookieBehaviour() {
        createAdmin("editorNoRemember", "EDITOR", true, false);
        MockHttpServletRequest request = request();

        authService.login(
                new LoginRequest("editorNoRemember", PASSWORD, false),
                request,
                new MockHttpServletResponse()
        );

        assertThat(request.getAttribute(SpringSessionRememberMeServices.REMEMBER_ME_LOGIN_ATTR)).isNull();
    }

    @Test
    void failedLoginsArePersistedAndLockTheAccount() {
        AdminUser admin = createAdmin("editor2", "EDITOR", true, false);
        MockHttpServletRequest request = request();

        for (int i = 0; i < 4; i++) {
            assertThatThrownBy(() -> authService.login(
                    new LoginRequest("editor2", "Wrong-Password-123!", false),
                    request,
                    new MockHttpServletResponse()
            )).isInstanceOf(UnauthorizedException.class);
        }

        assertThat(reload(admin).getFailedLoginAttempts()).isEqualTo(4);

        assertThatThrownBy(() -> authService.login(
                new LoginRequest("editor2", "Wrong-Password-123!", false),
                request,
                new MockHttpServletResponse()
        )).isInstanceOf(UnauthorizedException.class);

        AdminUser locked = reload(admin);
        assertThat(locked.getFailedLoginAttempts()).isZero();
        assertThat(locked.getLockedUntil()).isNotNull();
        assertThat(locked.getLockedUntil()).isAfter(OffsetDateTime.now().minusMinutes(1));

        assertThatThrownBy(() -> authService.login(
                new LoginRequest("editor2", PASSWORD, false),
                request,
                new MockHttpServletResponse()
        )).isInstanceOf(TooManyRequestsException.class);

        assertThat(auditCount(AuditActions.LOGIN_FAILED)).isEqualTo(4);
        assertThat(auditCount(AuditActions.LOGIN_LOCKED)).isEqualTo(2);
    }

    @Test
    void disabledAccountCannotLoginAndTheAttemptIsAudited() {
        createAdmin("reader1", "READER", false, false);

        assertThatThrownBy(() -> authService.login(
                new LoginRequest("reader1", PASSWORD, false),
                request(),
                new MockHttpServletResponse()
        )).isInstanceOf(UnauthorizedException.class);

        assertThat(auditCount(AuditActions.LOGIN_FAILED)).isEqualTo(1);
    }

    @Test
    void changePasswordUpdatesTheHashInvalidatesResetTokensAndKeepsTheSession() {
        AdminUser admin = createAdmin("editor3", "EDITOR", true, false);
        authenticateAs(admin);

        AdminPasswordResetToken resetToken = new AdminPasswordResetToken();
        resetToken.setAdminUser(admin);
        resetToken.setTokenHash(passwordService.sha256Hex("pending-reset-token"));
        resetToken.setExpiresAt(OffsetDateTime.now().plusMinutes(10));
        resetToken = resetTokenRepository.save(resetToken);

        MockHttpServletRequest request = request();
        AdminSessionResponse session = authService.changePassword(
                new ChangePasswordRequest(PASSWORD, NEW_PASSWORD),
                request
        );

        AdminUser updated = reload(admin);
        assertThat(passwordService.matches(NEW_PASSWORD, updated.getPasswordHash())).isTrue();
        assertThat(passwordService.matches(PASSWORD, updated.getPasswordHash())).isFalse();
        assertThat(updated.isMustChangePassword()).isFalse();
        assertThat(resetTokenRepository.findById(resetToken.getId()).orElseThrow().getUsedAt()).isNotNull();
        assertThat(auditCount(AuditActions.PASSWORD_CHANGED)).isEqualTo(1);

        assertThat(emailOutboxRepository.findAll())
                .anySatisfy(email -> {
                    assertThat(email.getKind()).isEqualTo("PASSWORD_CHANGED");
                    assertThat(email.getStatus()).isEqualTo(EmailStatus.PENDING);
                });

        assertThat(session.username()).isEqualTo("editor3");
        assertThat(request.getSession(false)).isNotNull();
        SecurityContext context = (SecurityContext) request.getSession(false)
                .getAttribute(HttpSessionSecurityContextRepository.SPRING_SECURITY_CONTEXT_KEY);
        AdminPrincipal principal = (AdminPrincipal) context.getAuthentication().getPrincipal();
        assertThat(principal.passwordVersion()).isEqualTo(AuthService.passwordVersion(updated));
    }

    @Test
    void changePasswordRejectsAWrongCurrentPassword() {
        AdminUser admin = createAdmin("editor4", "EDITOR", true, false);
        authenticateAs(admin);

        assertThatThrownBy(() -> authService.changePassword(
                new ChangePasswordRequest("Wrong-Current-Password!", NEW_PASSWORD),
                request()
        )).isInstanceOf(BadRequestException.class);

        assertThat(passwordService.matches(PASSWORD, reload(admin).getPasswordHash())).isTrue();
        assertThat(auditCount(AuditActions.PASSWORD_CHANGED)).isZero();
    }

    @Test
    void registerPrimaryConsumesTheTokenAndClosesRegistration() throws Exception {
        deleteConfigFile();
        String token = passwordService.randomToken();
        settingsService.set(AdminSettingsService.PRIMARY_COMPLETED, "false");
        settingsService.set(AdminSettingsService.PRIMARY_TOKEN_HASH, passwordService.sha256Hex(token));

        OneTimePasswordResponse response = authService.registerPrimary(
                new RegisterPrimaryRequest(token, "primary1", "primary1@example.test", "Principal"),
                request()
        );

        AdminUser primary = adminUserRepository.findByUsernameIgnoreCase("primary1").orElseThrow();
        assertThat(primary.getRole().getCode()).isEqualTo("ADMIN_PRIMARY");
        assertThat(primary.isActive()).isTrue();
        assertThat(primary.isMustChangePassword()).isFalse();
        assertThat(passwordService.matches(response.password(), primary.getPasswordHash())).isTrue();
        assertThat(response.password()).hasSizeGreaterThanOrEqualTo(16);

        assertThat(settingsService.getBoolean(AdminSettingsService.PRIMARY_COMPLETED, false)).isTrue();
        assertThat(settingsService.get(AdminSettingsService.PRIMARY_TOKEN_HASH)).isEmpty();
        assertThat(auditCount(AuditActions.PRIMARY_REGISTERED)).isEqualTo(1);

        AdminConfigFileService.BootstrapConfig config = configFileService.read().orElseThrow();
        assertThat(config.primaryRegistration().completed()).isTrue();
        assertThat(config.primaryRegistration().token()).isNull();

        assertThatThrownBy(() -> authService.registerPrimary(
                new RegisterPrimaryRequest(token, "primary2", "primary2@example.test", null),
                request()
        )).isInstanceOf(BadRequestException.class);

        // El rechazo se audita y no debe revertirse con el 400.
        assertThat(auditCount(AuditActions.PRIMARY_REGISTRATION_REJECTED)).isEqualTo(1);
        assertThat(adminUserRepository.findAllByRole_CodeOrderByIdAsc("ADMIN_PRIMARY")).hasSize(1);
    }

    @Test
    void bootstrapStatusReflectsThePrimaryRegistrationState() throws Exception {
        deleteConfigFile();
        String token = passwordService.randomToken();
        settingsService.set(AdminSettingsService.PRIMARY_COMPLETED, "false");
        settingsService.set(AdminSettingsService.PRIMARY_TOKEN_HASH, passwordService.sha256Hex(token));

        BootstrapStatusResponse open = authService.bootstrapStatus();
        assertThat(open.superAdminExists()).isFalse();
        assertThat(open.primaryRegistered()).isFalse();
        assertThat(open.primaryRegistrationOpen()).isTrue();

        authService.registerPrimary(
                new RegisterPrimaryRequest(token, "primary3", "primary3@example.test", null),
                request()
        );

        BootstrapStatusResponse closed = authService.bootstrapStatus();
        assertThat(closed.primaryRegistered()).isTrue();
        assertThat(closed.primaryRegistrationOpen()).isFalse();
    }
}
