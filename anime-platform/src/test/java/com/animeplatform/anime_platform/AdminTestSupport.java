package com.animeplatform.anime_platform;

import com.animeplatform.anime_platform.models.AdminPasswordResetToken;
import com.animeplatform.anime_platform.models.AdminRole;
import com.animeplatform.anime_platform.models.AdminUser;
import com.animeplatform.anime_platform.repositories.AdminAuditLogRepository;
import com.animeplatform.anime_platform.repositories.AdminPasswordResetRequestRepository;
import com.animeplatform.anime_platform.repositories.AdminPasswordResetTokenRepository;
import com.animeplatform.anime_platform.repositories.AdminRoleRepository;
import com.animeplatform.anime_platform.repositories.AdminUserRepository;
import com.animeplatform.anime_platform.repositories.EmailOutboxRepository;
import com.animeplatform.anime_platform.security.AdminPrincipal;
import com.animeplatform.anime_platform.services.admin.adminConfigFile.AdminConfigFileService;
import com.animeplatform.anime_platform.services.admin.admin.AdminService;
import com.animeplatform.anime_platform.services.admin.adminSetting.AdminSettingsService;
import com.animeplatform.anime_platform.services.admin.auth.AuthService;
import com.animeplatform.anime_platform.services.admin.password.passwordService.PasswordService;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.test.context.ActiveProfiles;

import java.io.IOException;
import java.nio.file.Files;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * Base para las pruebas de integración de administradores. La base H2 usa el
 * esquema generado por JPA (Flyway está desactivado en pruebas), así que los
 * roles y permisos que en producción siembra la migración V2 se insertan aquí.
 */
@SpringBootTest
@ActiveProfiles("test")
public abstract class AdminTestSupport {

    protected static final String PASSWORD = "Zx9!mQ2#vL7@pR4$";
    protected static final String NEW_PASSWORD = "Kp8@nR3#wT6!yU1$";

    private static final AtomicInteger IP_COUNTER = new AtomicInteger(1);

    private static final Map<String, Integer> ROLES = new LinkedHashMap<>();
    private static final Map<String, List<String>> ROLE_PERMISSIONS = new LinkedHashMap<>();
    private static final List<String> ALL_PERMISSIONS = List.of(
            "CONTENT_READ",
            "CONTENT_CREATE",
            "CONTENT_UPDATE",
            "CONTENT_DELETE",
            "STORAGE_READ",
            "STORAGE_WRITE",
            "STORAGE_DELETE",
            "ADMIN_MANAGE",
            "AUDIT_READ",
            "ACCOUNT_MANAGE"
    );

    static {
        ROLES.put("SUPER_ADMIN", 100);
        ROLES.put("ADMIN_PRIMARY", 80);
        ROLES.put("ADMIN", 60);
        ROLES.put("EDITOR", 40);
        ROLES.put("WRITER", 30);
        ROLES.put("DELETER", 20);
        ROLES.put("READER", 10);

        ROLE_PERMISSIONS.put("SUPER_ADMIN", ALL_PERMISSIONS);
        ROLE_PERMISSIONS.put("ADMIN_PRIMARY", ALL_PERMISSIONS);
        ROLE_PERMISSIONS.put("ADMIN", List.of(
                "CONTENT_READ", "CONTENT_CREATE", "CONTENT_UPDATE", "CONTENT_DELETE",
                "STORAGE_READ", "STORAGE_WRITE", "STORAGE_DELETE"
        ));
        ROLE_PERMISSIONS.put("EDITOR", List.of(
                "CONTENT_READ", "CONTENT_CREATE", "CONTENT_UPDATE",
                "STORAGE_READ", "STORAGE_WRITE"
        ));
        ROLE_PERMISSIONS.put("WRITER", List.of(
                "CONTENT_READ", "CONTENT_CREATE", "STORAGE_READ", "STORAGE_WRITE"
        ));
        ROLE_PERMISSIONS.put("DELETER", List.of(
                "CONTENT_READ", "CONTENT_DELETE", "STORAGE_READ", "STORAGE_DELETE"
        ));
        ROLE_PERMISSIONS.put("READER", List.of("CONTENT_READ", "STORAGE_READ"));
    }

    @Autowired
    protected JdbcTemplate jdbcTemplate;
    @Autowired
    protected AdminUserRepository adminUserRepository;
    @Autowired
    protected AdminRoleRepository adminRoleRepository;
    @Autowired
    protected AdminAuditLogRepository auditLogRepository;
    @Autowired
    protected AdminPasswordResetTokenRepository resetTokenRepository;
    @Autowired
    protected AdminPasswordResetRequestRepository resetRequestRepository;
    @Autowired
    protected EmailOutboxRepository emailOutboxRepository;
    @Autowired
    protected AdminSettingsService settingsService;
    @Autowired
    protected AdminConfigFileService configFileService;
    @Autowired
    protected PasswordService passwordService;
    @Autowired
    protected AuthService authService;
    @Autowired
    protected AdminService adminService;

    @BeforeEach
    void resetAdminData() throws IOException {
        SecurityContextHolder.clearContext();
        clearConfigDirectory();

        jdbcTemplate.update("delete from profile_episode_rating");
        jdbcTemplate.update("delete from profile_media_rating");
        jdbcTemplate.update("delete from profile_season_watch");
        jdbcTemplate.update("delete from profile_watch_progress");
        jdbcTemplate.update("delete from profile_list");
        jdbcTemplate.update("delete from profile");
        jdbcTemplate.update("delete from account");

        jdbcTemplate.update("delete from admin_audit_log");
        jdbcTemplate.update("delete from admin_password_reset_token");
        jdbcTemplate.update("delete from admin_password_reset_request");
        jdbcTemplate.update("delete from email_outbox");
        jdbcTemplate.update("delete from admin_user");
        jdbcTemplate.update("delete from admin_system_setting");

        seedRolesAndPermissions();
    }

    @AfterEach
    void clearSecurityContext() {
        SecurityContextHolder.clearContext();
    }

    protected void seedRolesAndPermissions() {
        for (String permission : ALL_PERMISSIONS) {
            Integer count = jdbcTemplate.queryForObject(
                    "select count(*) from admin_permission where code = ?",
                    Integer.class,
                    permission
            );
            if (count != null && count == 0) {
                jdbcTemplate.update(
                        "insert into admin_permission(code, description) values (?, ?)",
                        permission,
                        permission
                );
            }
        }

        for (Map.Entry<String, Integer> role : ROLES.entrySet()) {
            Integer count = jdbcTemplate.queryForObject(
                    "select count(*) from admin_role where code = ?",
                    Integer.class,
                    role.getKey()
            );
            if (count != null && count == 0) {
                jdbcTemplate.update(
                        "insert into admin_role(code, name, level, description) values (?, ?, ?, ?)",
                        role.getKey(),
                        role.getKey(),
                        role.getValue(),
                        role.getKey()
                );
            }
        }

        for (Map.Entry<String, List<String>> entry : ROLE_PERMISSIONS.entrySet()) {
            for (String permission : entry.getValue()) {
                Integer count = jdbcTemplate.queryForObject(
                        "select count(*) from admin_role_permission where role_code = ? and permission_code = ?",
                        Integer.class,
                        entry.getKey(),
                        permission
                );
                if (count != null && count == 0) {
                    jdbcTemplate.update(
                            "insert into admin_role_permission(role_code, permission_code) values (?, ?)",
                            entry.getKey(),
                            permission
                    );
                }
            }
        }
    }

    protected AdminUser createAdmin(String username, String roleCode, boolean active, boolean mustChangePassword) {
        return createAdmin(username, roleCode, active, mustChangePassword, PASSWORD);
    }

    protected AdminUser createAdmin(
            String username,
            String roleCode,
            boolean active,
            boolean mustChangePassword,
            String rawPassword
    ) {
        AdminRole role = adminRoleRepository.findByCode(roleCode)
                .orElseThrow(() -> new IllegalStateException("Falta el rol " + roleCode));

        AdminUser admin = new AdminUser();
        admin.setUsername(username);
        admin.setEmail(username + "@example.test");
        admin.setDisplayName(username);
        admin.setPasswordHash(passwordService.hash(rawPassword));
        admin.setRole(role);
        admin.setActive(active);
        admin.setMustChangePassword(mustChangePassword);
        admin.setPasswordChangedAt(OffsetDateTime.now());
        return adminUserRepository.save(admin);
    }

    protected AdminPrincipal authenticateAs(AdminUser admin) {
        AdminPrincipal principal = authService.toPrincipal(admin);
        SecurityContextHolder.getContext().setAuthentication(
                new UsernamePasswordAuthenticationToken(
                        principal,
                        null,
                        principal.getAuthorities()
                )
        );
        return principal;
    }

    protected MockHttpServletRequest request() {
        MockHttpServletRequest request = new MockHttpServletRequest();
        request.setRemoteAddr(uniqueIp());
        request.addHeader("User-Agent", "JUnit");
        return request;
    }

    protected String uniqueIp() {
        int value = IP_COUNTER.getAndIncrement();
        return "203.0.113." + ((value % 250) + 1);
    }

    protected long auditCount(String action) {
        Long count = jdbcTemplate.queryForObject(
                "select count(*) from admin_audit_log where action = ?",
                Long.class,
                action
        );
        return count == null ? 0 : count;
    }

    protected AdminUser reload(AdminUser admin) {
        return adminUserRepository.findById(admin.getId()).orElseThrow();
    }

    protected AdminPasswordResetToken createResetToken(AdminUser admin, String rawToken) {
        AdminPasswordResetToken token = new AdminPasswordResetToken();
        token.setAdminUser(admin);
        token.setTokenHash(passwordService.sha256Hex(rawToken));
        token.setExpiresAt(OffsetDateTime.now().plusMinutes(10));
        return resetTokenRepository.save(token);
    }

    protected void insertResetRequest(
            Long adminUserId,
            String email,
            String ipAddress,
            OffsetDateTime requestedAt
    ) {
        jdbcTemplate.update(
                """
                insert into admin_password_reset_request(admin_user_id, email, ip_address, requested_at)
                values (?, ?, ?, ?)
                """,
                adminUserId,
                email,
                ipAddress,
                requestedAt
        );
    }

    protected void deleteConfigFile() throws IOException {
        Files.deleteIfExists(configFileService.configFile());
    }

    protected void clearConfigDirectory() throws IOException {
        if (Files.isDirectory(configFileService.configDirectory())) {
            try (var files = Files.list(configFileService.configDirectory())) {
                List<java.nio.file.Path> paths = new ArrayList<>(files.toList());
                for (var path : paths) {
                    Files.deleteIfExists(path);
                }
            }
        }
    }
}
