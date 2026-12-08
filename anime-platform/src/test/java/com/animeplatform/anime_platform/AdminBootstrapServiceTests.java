package com.animeplatform.anime_platform;

import com.animeplatform.anime_platform.dtos.admin.RegisterPrimaryRequest;
import com.animeplatform.anime_platform.models.AdminUser;
import com.animeplatform.anime_platform.services.admin.AdminBootstrapService;
import com.animeplatform.anime_platform.services.admin.AdminConfigFileService;
import com.animeplatform.anime_platform.services.admin.AdminSettingsService;
import com.animeplatform.anime_platform.services.admin.AuditActions;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.TestPropertySource;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

@TestPropertySource(properties =
        "spring.datasource.url=jdbc:h2:mem:admin-bootstrap-tests;MODE=PostgreSQL;DATABASE_TO_LOWER=TRUE;DB_CLOSE_DELAY=-1")
class AdminBootstrapServiceTests extends AdminTestSupport {

    @Autowired
    private AdminBootstrapService bootstrapService;

    @Test
    void bootstrapCreatesTheSuperAdminAndThePrimaryRegistrationToken() {
        bootstrapService.bootstrap();

        List<AdminUser> superAdmins = adminUserRepository.findAllByRole_CodeOrderByIdAsc("SUPER_ADMIN");
        assertThat(superAdmins).hasSize(1);
        AdminUser superAdmin = superAdmins.getFirst();
        assertThat(superAdmin.isActive()).isTrue();
        assertThat(superAdmin.isSuperAdmin()).isTrue();

        AdminConfigFileService.BootstrapConfig config = configFileService.read().orElseThrow();
        assertThat(config.superAdmin()).isNotNull();
        assertThat(config.superAdmin().username()).isEqualTo(superAdmin.getUsername());
        assertThat(config.superAdmin().email()).isEqualTo(superAdmin.getEmail());
        assertThat(passwordService.matches(
                config.superAdmin().password(),
                superAdmin.getPasswordHash()
        )).isTrue();

        assertThat(config.primaryRegistration().completed()).isFalse();
        String token = config.primaryRegistration().token();
        assertThat(token).isNotBlank();
        assertThat(passwordService.tokenMatches(
                token,
                settingsService.get(AdminSettingsService.PRIMARY_TOKEN_HASH).orElseThrow()
        )).isTrue();

        assertThat(auditCount(AuditActions.SUPER_ADMIN_CREATED)).isEqualTo(1);
        assertThat(auditCount(AuditActions.PRIMARY_TOKEN_CREATED)).isEqualTo(1);
    }

    @Test
    void bootstrapIsIdempotentAndKeepsTheSamePasswordAndToken() {
        bootstrapService.bootstrap();
        AdminUser superAdmin = adminUserRepository
                .findAllByRole_CodeOrderByIdAsc("SUPER_ADMIN")
                .getFirst();
        String passwordHash = superAdmin.getPasswordHash();
        AdminConfigFileService.BootstrapConfig firstConfig = configFileService.read().orElseThrow();

        bootstrapService.bootstrap();

        assertThat(adminUserRepository.findAllByRole_CodeOrderByIdAsc("SUPER_ADMIN")).hasSize(1);
        assertThat(reload(superAdmin).getPasswordHash()).isEqualTo(passwordHash);

        AdminConfigFileService.BootstrapConfig secondConfig = configFileService.read().orElseThrow();
        assertThat(secondConfig.superAdmin().password()).isEqualTo(firstConfig.superAdmin().password());
        assertThat(secondConfig.primaryRegistration().token())
                .isEqualTo(firstConfig.primaryRegistration().token());
        assertThat(auditCount(AuditActions.SUPER_ADMIN_CREATED)).isEqualTo(1);
        assertThat(auditCount(AuditActions.PRIMARY_TOKEN_CREATED)).isEqualTo(1);
    }

    @Test
    void bootstrapRestoresTheSuperAdminPasswordFromTheRecoveryFile() {
        bootstrapService.bootstrap();
        AdminUser superAdmin = adminUserRepository
                .findAllByRole_CodeOrderByIdAsc("SUPER_ADMIN")
                .getFirst();
        String recoveryPassword = configFileService.read().orElseThrow().superAdmin().password();

        superAdmin.setPasswordHash(passwordService.hash("Different-Password-1!"));
        adminUserRepository.save(superAdmin);

        bootstrapService.bootstrap();

        assertThat(passwordService.matches(
                recoveryPassword,
                reload(superAdmin).getPasswordHash()
        )).isTrue();
        assertThat(auditCount(AuditActions.SUPER_ADMIN_RECOVERED)).isEqualTo(1);
    }

    @Test
    void anInactivePrimaryKeepsRegistrationClosedAfterBootstrap() {
        createAdmin("primary1", "ADMIN_PRIMARY", false, false);

        bootstrapService.bootstrap();

        assertThat(settingsService.getBoolean(AdminSettingsService.PRIMARY_COMPLETED, false)).isTrue();
        assertThat(settingsService.get(AdminSettingsService.PRIMARY_TOKEN_HASH)).isEmpty();

        AdminConfigFileService.BootstrapConfig config = configFileService.read().orElseThrow();
        assertThat(config.primaryRegistration().completed()).isTrue();
        assertThat(config.primaryRegistration().token()).isNull();
        assertThat(authService.bootstrapStatus().primaryRegistrationOpen()).isFalse();
    }

    @Test
    void aCompletedRegistrationWithoutAnActivePrimaryStaysClosed() {
        settingsService.set(AdminSettingsService.PRIMARY_COMPLETED, "true");
        settingsService.set(AdminSettingsService.PRIMARY_TOKEN_HASH, passwordService.sha256Hex("old-token"));

        bootstrapService.bootstrap();

        assertThat(settingsService.getBoolean(AdminSettingsService.PRIMARY_COMPLETED, false)).isTrue();
        assertThat(settingsService.get(AdminSettingsService.PRIMARY_TOKEN_HASH)).isEmpty();

        AdminConfigFileService.BootstrapConfig config = configFileService.read().orElseThrow();
        assertThat(config.primaryRegistration().completed()).isTrue();
        assertThat(config.primaryRegistration().token()).isNull();
        assertThat(authService.bootstrapStatus().primaryRegistrationOpen()).isFalse();
    }

    @Test
    void bootstrapDoesNotCreateANewTokenAfterSelfRegistration() throws Exception {
        deleteConfigFile();
        String token = passwordService.randomToken();
        settingsService.set(AdminSettingsService.PRIMARY_COMPLETED, "false");
        settingsService.set(AdminSettingsService.PRIMARY_TOKEN_HASH, passwordService.sha256Hex(token));
        configFileService.updatePrimaryRegistration(false, token);

        authService.registerPrimary(
                new RegisterPrimaryRequest(token, "primary1", "primary1@example.test", null),
                request()
        );

        bootstrapService.bootstrap();

        assertThat(settingsService.getBoolean(AdminSettingsService.PRIMARY_COMPLETED, false)).isTrue();
        assertThat(settingsService.get(AdminSettingsService.PRIMARY_TOKEN_HASH)).isEmpty();

        AdminConfigFileService.BootstrapConfig config = configFileService.read().orElseThrow();
        assertThat(config.primaryRegistration().completed()).isTrue();
        assertThat(config.primaryRegistration().token()).isNull();
        assertThat(auditCount(AuditActions.PRIMARY_TOKEN_CREATED)).isZero();
        assertThat(authService.bootstrapStatus().primaryRegistrationOpen()).isFalse();
    }
}
