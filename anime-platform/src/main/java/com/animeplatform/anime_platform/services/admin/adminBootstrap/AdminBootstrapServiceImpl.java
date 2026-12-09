package com.animeplatform.anime_platform.services.admin.adminBootstrap;

import com.animeplatform.anime_platform.dtos.admin.configFile.BootstrapConfig;
import com.animeplatform.anime_platform.dtos.admin.configFile.SuperAdmin;
import com.animeplatform.anime_platform.models.AdminRole;
import com.animeplatform.anime_platform.models.AdminUser;
import com.animeplatform.anime_platform.repositories.AdminRoleRepository;
import com.animeplatform.anime_platform.repositories.AdminUserRepository;
import com.animeplatform.anime_platform.services.admin.adminConfigFile.AdminConfigFileService;
import com.animeplatform.anime_platform.services.admin.adminSetting.AdminSettingsService;
import com.animeplatform.anime_platform.utils.constants.AuditActions;
import com.animeplatform.anime_platform.services.admin.audit.AuditService;
import com.animeplatform.anime_platform.services.admin.password.passwordService.PasswordService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.Optional;

@Slf4j
@Component
@Order(20)
@RequiredArgsConstructor
public class AdminBootstrapServiceImpl implements AdminBootstrapService {

    private static final String SUPER_ADMIN = "SUPER_ADMIN";
    private static final String ADMIN_PRIMARY = "ADMIN_PRIMARY";

    private final AdminUserRepository adminUserRepository;
    private final AdminRoleRepository adminRoleRepository;
    private final AdminSettingsService settingsService;
    private final AdminConfigFileService configFileService;
    private final PasswordService passwordService;
    private final AuditService auditService;

    @Value("${app.bootstrap.enabled:true}")
    private boolean bootstrapEnabled;

    @Value("${app.bootstrap.username:admin}")
    private String bootstrapUsername;

    @Value("${app.bootstrap.email:admin@animedb.local}")
    private String bootstrapEmail;

    @Override
    @Transactional
    public void run(ApplicationArguments args) {
        if (!bootstrapEnabled) {
            log.info("Bootstrap de administradores desactivado (app.bootstrap.enabled=false)");
            return;
        }
        bootstrap();
    }

    public void bootstrap() {
        AdminRole superRole = adminRoleRepository.findByCode(SUPER_ADMIN)
                .orElseThrow(() -> new IllegalStateException(
                        "No existe el rol SUPER_ADMIN. Revisa la migración V2."
                ));

        List<AdminUser> superAdmins = adminUserRepository.findAllByRole_CodeOrderByIdAsc(SUPER_ADMIN);
        AdminUser superAdmin = superAdmins.stream().filter(AdminUser::isActive).findFirst().orElse(null);
        boolean created = false;

        if (superAdmin == null && !superAdmins.isEmpty()) {
            superAdmin = superAdmins.getFirst();
            superAdmin.setActive(true);
            superAdmin.setRole(superRole);
            log.warn("Se reactiva el superadministrador existente '{}'", superAdmin.getUsername());
        }

        if (superAdmin == null) {
            String generated = passwordService.generate(24);
            superAdmin = new AdminUser();
            superAdmin.setUsername(uniqueUsername(bootstrapUsername));
            superAdmin.setEmail(uniqueEmail(bootstrapEmail));
            superAdmin.setDisplayName("Superadministrador");
            superAdmin.setRole(superRole);
            superAdmin.setPasswordHash(passwordService.hash(generated));
            superAdmin.setActive(true);
            superAdmin.setMustChangePassword(false);
            superAdmin.setPasswordChangedAt(OffsetDateTime.now());
            superAdmin = adminUserRepository.save(superAdmin);
            created = true;

            configFileService.updateSuperAdmin(
                    superAdmin.getUsername(),
                    superAdmin.getEmail(),
                    generated
            );
            auditService.record(
                    null,
                    AuditActions.SUPER_ADMIN_CREATED,
                    "ADMIN_USER",
                    String.valueOf(superAdmin.getId()),
                    Map.of("username", superAdmin.getUsername())
            );
            log.warn("""
                    ============================================================
                     Se ha creado el SUPER_ADMIN '{}'.
                     Credenciales guardadas en: {}
                     ============================================================
                    """, superAdmin.getUsername(), configFileService.configFile());
        } else {
            synchronizeSuperAdmin(superAdmin, created);
        }

        configurePrimaryRegistration();
    }

    private void synchronizeSuperAdmin(AdminUser superAdmin, boolean created) {
        Optional<BootstrapConfig> configOptional = configFileService.read();
        SuperAdmin fileSuperAdmin = configOptional.map(BootstrapConfig::superAdmin).orElse(null);

        if (!created && fileSuperAdmin != null
                && fileSuperAdmin.password() != null
                && !fileSuperAdmin.password().isBlank()) {
            if (!passwordService.matches(fileSuperAdmin.password(), superAdmin.getPasswordHash())) {
                superAdmin.setPasswordHash(passwordService.hash(fileSuperAdmin.password()));
                superAdmin.setPasswordChangedAt(OffsetDateTime.now());
                adminUserRepository.save(superAdmin);
                auditService.record(
                        null,
                        AuditActions.SUPER_ADMIN_RECOVERED,
                        "ADMIN_USER",
                        String.valueOf(superAdmin.getId()),
                        Map.of("source", configFileService.configFile().toString())
                );
                log.warn("Contraseña del superadministrador restaurada desde {}", configFileService.configFile());
            }
            // La identidad de la base de datos manda; el archivo se sincroniza.
            if (!superAdmin.getUsername().equals(fileSuperAdmin.username())
                    || !superAdmin.getEmail().equals(fileSuperAdmin.email())) {
                configFileService.updateSuperAdmin(
                        superAdmin.getUsername(),
                        superAdmin.getEmail(),
                        fileSuperAdmin.password()
                );
            }
            return;
        }

        if (!created) {
            String generated = passwordService.generate(24);
            superAdmin.setPasswordHash(passwordService.hash(generated));
            superAdmin.setPasswordChangedAt(OffsetDateTime.now());
            superAdmin.setActive(true);
            adminUserRepository.save(superAdmin);
            configFileService.updateSuperAdmin(
                    superAdmin.getUsername(),
                    superAdmin.getEmail(),
                    generated
            );
            auditService.record(
                    null,
                    AuditActions.SUPER_ADMIN_RECOVERED,
                    "ADMIN_USER",
                    String.valueOf(superAdmin.getId()),
                    Map.of("reason", "archivo de recuperación ausente o incompleto")
            );
            log.warn("""
                    ============================================================
                     No había credenciales válidas del SUPER_ADMIN.
                     Se generó una contraseña nueva en: {}
                     ============================================================
                    """, configFileService.configFile());
        }
    }

    private void configurePrimaryRegistration() {
        boolean primaryExists = adminUserRepository.existsByRole_Code(ADMIN_PRIMARY);

        if (primaryExists) {
            // Aunque el primary esté desactivado, el autorregistro queda cerrado:
            // el superadministrador debe crear el reemplazo desde el panel.
            settingsService.set(AdminSettingsService.PRIMARY_COMPLETED, "true");
            settingsService.delete(AdminSettingsService.PRIMARY_TOKEN_HASH);
            configFileService.updatePrimaryRegistration(true, null);
            return;
        }

        boolean completed = settingsService.getBoolean(AdminSettingsService.PRIMARY_COMPLETED, false);
        if (completed) {
            // El primary existió y fue desactivado o eliminado. El autorregistro
            // queda cerrado; solo el superadministrador puede crear un reemplazo.
            settingsService.delete(AdminSettingsService.PRIMARY_TOKEN_HASH);
            configFileService.updatePrimaryRegistration(true, null);
            return;
        }

        String storedHash = settingsService.get(AdminSettingsService.PRIMARY_TOKEN_HASH).orElse(null);
        BootstrapConfig config = configFileService.read().orElseGet(AdminConfigFileService::emptyConfig);
        String configToken = config.primaryRegistration() == null
                ? null
                : config.primaryRegistration().token();

        boolean configTokenValid = configToken != null
                && storedHash != null
                && passwordService.tokenMatches(configToken, storedHash);

        if (!configTokenValid) {
            String token = passwordService.randomToken();
            settingsService.set(AdminSettingsService.PRIMARY_TOKEN_HASH, passwordService.sha256Hex(token));
            settingsService.set(AdminSettingsService.PRIMARY_COMPLETED, "false");
            configFileService.updatePrimaryRegistration(false, token);

            auditService.record(
                    null,
                    AuditActions.PRIMARY_TOKEN_CREATED,
                    "ADMIN_SETTING",
                    AdminSettingsService.PRIMARY_TOKEN_HASH,
                    Map.of("path", configFileService.configFile().toString())
            );
            log.warn("Token de autorregistro del ADMIN_PRIMARY disponible en {}", configFileService.configFile());
        }
    }

    private String uniqueUsername(String desired) {
        String base = desired == null || desired.isBlank() ? "admin" : desired.trim();
        String candidate = base;
        int suffix = 1;
        while (adminUserRepository.existsByUsernameIgnoreCase(candidate)) {
            candidate = base + suffix++;
        }
        return candidate;
    }

    private String uniqueEmail(String desired) {
        String base = desired == null || desired.isBlank() ? "admin@animedb.local" : desired.trim();
        if (!adminUserRepository.existsByEmailIgnoreCase(base)) {
            return base;
        }
        int at = base.indexOf('@');
        String local = at > 0 ? base.substring(0, at) : base;
        String domain = at > 0 ? base.substring(at) : "@animedb.local";
        int suffix = 1;
        String candidate = base;
        while (adminUserRepository.existsByEmailIgnoreCase(candidate)) {
            candidate = local + "+" + suffix++ + domain;
        }
        return candidate;
    }
}
