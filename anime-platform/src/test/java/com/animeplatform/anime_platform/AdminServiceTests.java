package com.animeplatform.anime_platform;

import com.animeplatform.anime_platform.config.exceptions.ConflictException;
import com.animeplatform.anime_platform.config.exceptions.ForbiddenException;
import com.animeplatform.anime_platform.dtos.admin.AdminResponse;
import com.animeplatform.anime_platform.dtos.admin.CreateAdminRequest;
import com.animeplatform.anime_platform.dtos.admin.OneTimePasswordResponse;
import com.animeplatform.anime_platform.dtos.admin.RoleResponse;
import com.animeplatform.anime_platform.dtos.admin.UpdateAdminRequest;
import com.animeplatform.anime_platform.models.AdminPasswordResetToken;
import com.animeplatform.anime_platform.models.AdminUser;
import com.animeplatform.anime_platform.services.admin.AdminConfigFileService;
import com.animeplatform.anime_platform.services.admin.AdminSettingsService;
import com.animeplatform.anime_platform.services.admin.AuditActions;
import org.junit.jupiter.api.Test;
import org.springframework.test.context.TestPropertySource;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

@TestPropertySource(properties =
        "spring.datasource.url=jdbc:h2:mem:admin-crud-tests;MODE=PostgreSQL;DATABASE_TO_LOWER=TRUE;DB_CLOSE_DELAY=-1")
class AdminServiceTests extends AdminTestSupport {

    @Test
    void superAdminCanCreateThePrimaryAndRegistrationClosesImmediately() throws Exception {
        AdminUser superAdmin = createAdmin("root", "SUPER_ADMIN", true, false);
        authenticateAs(superAdmin);

        settingsService.set(AdminSettingsService.PRIMARY_COMPLETED, "false");
        settingsService.set(AdminSettingsService.PRIMARY_TOKEN_HASH, passwordService.sha256Hex("token"));
        configFileService.updatePrimaryRegistration(false, "token");

        OneTimePasswordResponse response = adminService.create(new CreateAdminRequest(
                "primary1",
                "primary1@example.test",
                "Administrador principal",
                "ADMIN_PRIMARY",
                false
        ));

        assertThat(response.admin().roleCode()).isEqualTo("ADMIN_PRIMARY");
        assertThat(response.password()).hasSizeGreaterThanOrEqualTo(16);
        assertThat(settingsService.getBoolean(AdminSettingsService.PRIMARY_COMPLETED, false)).isTrue();
        assertThat(settingsService.get(AdminSettingsService.PRIMARY_TOKEN_HASH)).isEmpty();

        AdminConfigFileService.BootstrapConfig config = configFileService.read().orElseThrow();
        assertThat(config.primaryRegistration().completed()).isTrue();
        assertThat(config.primaryRegistration().token()).isNull();

        assertThat(auditCount(AuditActions.ADMIN_CREATED)).isEqualTo(1);
    }

    @Test
    void onlyOneActivePrimaryCanExistAndTheSuperAdminCanReplaceAnInactiveOne() {
        AdminUser superAdmin = createAdmin("root", "SUPER_ADMIN", true, false);
        AdminUser primary = createAdmin("primary1", "ADMIN_PRIMARY", true, false);
        authenticateAs(superAdmin);

        assertThatThrownBy(() -> adminService.create(new CreateAdminRequest(
                "primary2",
                "primary2@example.test",
                null,
                "ADMIN_PRIMARY",
                false
        ))).isInstanceOf(ConflictException.class);

        adminService.deactivate(primary.getId());

        OneTimePasswordResponse replacement = adminService.create(new CreateAdminRequest(
                "primary2",
                "primary2@example.test",
                null,
                "ADMIN_PRIMARY",
                false
        ));

        assertThat(replacement.admin().roleCode()).isEqualTo("ADMIN_PRIMARY");
        assertThat(adminUserRepository.countByRole_CodeAndActiveTrue("ADMIN_PRIMARY")).isEqualTo(1);
        assertThat(auditCount(AuditActions.ADMIN_DEACTIVATED)).isEqualTo(1);
    }

    @Test
    void primaryCannotCreateAnotherPrimaryOrSuperAdmin() {
        AdminUser superAdmin = createAdmin("root", "SUPER_ADMIN", true, false);
        AdminUser primary = createAdmin("primary1", "ADMIN_PRIMARY", true, false);
        authenticateAs(primary);

        assertThatThrownBy(() -> adminService.create(new CreateAdminRequest(
                "primary2",
                "primary2@example.test",
                null,
                "ADMIN_PRIMARY",
                false
        ))).isInstanceOf(ForbiddenException.class);

        assertThatThrownBy(() -> adminService.create(new CreateAdminRequest(
                "root2",
                "root2@example.test",
                null,
                "SUPER_ADMIN",
                false
        ))).isInstanceOf(ForbiddenException.class);

        assertThatThrownBy(() -> adminService.update(
                superAdmin.getId(),
                new UpdateAdminRequest(null, null, null, false, null)
        )).isInstanceOf(ForbiddenException.class);

        OneTimePasswordResponse admin = adminService.create(new CreateAdminRequest(
                "admin1",
                "admin1@example.test",
                null,
                "ADMIN",
                false
        ));
        assertThat(admin.admin().roleCode()).isEqualTo("ADMIN");
    }

    @Test
    void adminCannotManagePeersOrHigherRoles() {
        AdminUser actor = createAdmin("admin1", "ADMIN", true, false);
        AdminUser peer = createAdmin("admin2", "ADMIN", true, false);
        AdminUser primary = createAdmin("primary1", "ADMIN_PRIMARY", true, false);
        authenticateAs(actor);

        assertThatThrownBy(() -> adminService.create(new CreateAdminRequest(
                "admin3",
                "admin3@example.test",
                null,
                "ADMIN",
                false
        ))).isInstanceOf(ForbiddenException.class);

        assertThatThrownBy(() -> adminService.update(
                peer.getId(),
                new UpdateAdminRequest("peer@example.test", null, null, null, null)
        )).isInstanceOf(ForbiddenException.class);

        assertThatThrownBy(() -> adminService.update(
                primary.getId(),
                new UpdateAdminRequest(null, null, null, false, null)
        )).isInstanceOf(ForbiddenException.class);

        OneTimePasswordResponse editor = adminService.create(new CreateAdminRequest(
                "editor1",
                "editor1@example.test",
                null,
                "EDITOR",
                false
        ));
        assertThat(editor.admin().roleCode()).isEqualTo("EDITOR");
    }

    @Test
    void nobodyCanDeactivateThemselvesOrChangeTheirOwnRole() {
        AdminUser primary = createAdmin("primary1", "ADMIN_PRIMARY", true, false);
        authenticateAs(primary);

        assertThatThrownBy(() -> adminService.deactivate(primary.getId()))
                .isInstanceOf(ForbiddenException.class);

        assertThatThrownBy(() -> adminService.update(
                primary.getId(),
                new UpdateAdminRequest(null, null, "ADMIN", null, null)
        )).isInstanceOf(ForbiddenException.class);

        assertThat(reload(primary).isActive()).isTrue();
        assertThat(reload(primary).getRole().getCode()).isEqualTo("ADMIN_PRIMARY");
    }

    @Test
    void changingTheEmailInvalidatesPendingResetTokens() {
        AdminUser superAdmin = createAdmin("root", "SUPER_ADMIN", true, false);
        AdminUser editor = createAdmin("editor1", "EDITOR", true, false);
        authenticateAs(superAdmin);

        AdminPasswordResetToken token = createResetToken(editor, "pending-reset-token");

        AdminResponse updated = adminService.update(
                editor.getId(),
                new UpdateAdminRequest("editor-new@example.test", null, null, null, null)
        );

        assertThat(updated.email()).isEqualTo("editor-new@example.test");
        assertThat(resetTokenRepository.findById(token.getId()).orElseThrow().getUsedAt()).isNotNull();
        assertThat(auditCount(AuditActions.ADMIN_UPDATED)).isEqualTo(1);
    }

    @Test
    void deactivatingAnAdminInvalidatesPendingResetTokens() {
        AdminUser superAdmin = createAdmin("root", "SUPER_ADMIN", true, false);
        AdminUser editor = createAdmin("editor1", "EDITOR", true, false);
        authenticateAs(superAdmin);

        AdminPasswordResetToken token = createResetToken(editor, "pending-reset-token");

        adminService.deactivate(editor.getId());

        assertThat(reload(editor).isActive()).isFalse();
        assertThat(resetTokenRepository.findById(token.getId()).orElseThrow().getUsedAt()).isNotNull();
        assertThat(auditCount(AuditActions.ADMIN_DEACTIVATED)).isEqualTo(1);
    }

    @Test
    void resettingAPasswordInvalidatesTokensAndReturnsAOneTimePassword() {
        AdminUser superAdmin = createAdmin("root", "SUPER_ADMIN", true, false);
        AdminUser editor = createAdmin("editor1", "EDITOR", true, false);
        authenticateAs(superAdmin);

        AdminPasswordResetToken token = createResetToken(editor, "pending-reset-token");

        OneTimePasswordResponse response = adminService.resetPassword(editor.getId(), true);
        AdminUser updated = reload(editor);

        assertThat(passwordService.matches(response.password(), updated.getPasswordHash())).isTrue();
        assertThat(updated.isMustChangePassword()).isTrue();
        assertThat(updated.getPasswordChangedAt()).isNotNull();
        assertThat(resetTokenRepository.findById(token.getId()).orElseThrow().getUsedAt()).isNotNull();
        assertThat(auditCount(AuditActions.ADMIN_PASSWORD_RESET)).isEqualTo(1);
    }

    @Test
    void assignableRolesExcludeSuperAdminAndRolesAtOrAboveTheActorLevel() {
        AdminUser primary = createAdmin("primary1", "ADMIN_PRIMARY", true, false);
        authenticateAs(primary);

        List<RoleResponse> roles = adminService.assignableRoles();
        assertThat(roles).extracting(RoleResponse::code)
                .containsExactly("ADMIN", "EDITOR", "WRITER", "DELETER", "READER");

        AdminUser admin = createAdmin("admin1", "ADMIN", true, false);
        authenticateAs(admin);

        assertThat(adminService.assignableRoles())
                .extracting(RoleResponse::code)
                .containsExactly("EDITOR", "WRITER", "DELETER", "READER");
    }
}
