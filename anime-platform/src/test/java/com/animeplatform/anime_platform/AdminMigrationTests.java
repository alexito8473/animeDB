package com.animeplatform.anime_platform;

import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.Test;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/**
 * La migración V2 usa índices parciales, pg_trgm y SQL específico de
 * PostgreSQL, así que no puede validarse contra H2. Sin Docker, la clase se
 * omite automáticamente.
 */
@Testcontainers(disabledWithoutDocker = true)
class AdminMigrationTests {

    @Container
    static final PostgreSQLContainer<?> POSTGRES =
            new PostgreSQLContainer<>("postgres:17-alpine");

    @Test
    void v2MigrationCreatesTheAdminSchemaSeedsAndDatabaseGuards() throws Exception {
        Flyway flyway = Flyway.configure()
                .dataSource(POSTGRES.getJdbcUrl(), POSTGRES.getUsername(), POSTGRES.getPassword())
                .locations("classpath:db/migration")
                .load();
        flyway.migrate();

        try (Connection connection = DriverManager.getConnection(
                POSTGRES.getJdbcUrl(),
                POSTGRES.getUsername(),
                POSTGRES.getPassword()
        )) {
            assertThat(count(connection, "select count(*) from admin_role")).isEqualTo(7);
            assertThat(count(connection, "select count(*) from admin_permission")).isEqualTo(10);
            assertThat(count(connection,
                    "select count(*) from admin_role_permission where role_code = 'SUPER_ADMIN'"))
                    .isEqualTo(10);
            assertThat(count(connection,
                    "select count(*) from admin_role_permission where role_code = 'ADMIN_PRIMARY'"))
                    .isEqualTo(10);
            assertThat(count(connection,
                    "select count(*) from admin_role_permission where role_code = 'ADMIN'"))
                    .isEqualTo(7);
            assertThat(count(connection,
                    "select count(*) from admin_role_permission where role_code = 'READER'"))
                    .isEqualTo(2);
            assertThat(count(connection,
                    "select count(*) from admin_role_permission where permission_code = 'ACCOUNT_MANAGE'"))
                    .isEqualTo(2);
            assertThat(count(connection,
                    "select count(*) from admin_role_permission "
                            + "where permission_code = 'ACCOUNT_MANAGE' "
                            + "and role_code in ('SUPER_ADMIN', 'ADMIN_PRIMARY')"))
                    .isEqualTo(2);
            assertThat(count(connection,
                    "select count(*) from information_schema.columns "
                            + "where table_name = 'account' and column_name in ("
                            + "'must_change_password', 'password_changed_at', 'session_version')"))
                    .isEqualTo(3);
            assertThat(count(connection,
                    "select count(*) from pg_extension where extname = 'pg_trgm'"))
                    .isEqualTo(1);
            assertThat(count(connection,
                    "select count(*) from admin_system_setting "
                            + "where setting_key = 'primary_registration.completed' "
                            + "and setting_value = 'false'"))
                    .isEqualTo(1);
            assertThat(count(connection,
                    "select count(*) from information_schema.columns "
                            + "where table_name = 'image_asset' and column_name = 'updated_at'"))
                    .isEqualTo(1);
            assertThat(count(connection,
                    "select count(*) from pg_indexes where indexname in ("
                            + "'idx_media_title_trgm',"
                            + "'idx_media_original_title_trgm',"
                            + "'idx_media_synopsis_trgm',"
                            + "'idx_episode_title_trgm',"
                            + "'idx_media_genre_cover',"
                            + "'idx_email_outbox_due',"
                            + "'idx_admin_audit_created')"))
                    .isEqualTo(7);

            // Un solo SUPER_ADMIN, esté activo o no.
            insertAdmin(connection, "super1", "super1@example.test", "SUPER_ADMIN", true);
            assertThatThrownBy(() ->
                    insertAdmin(connection, "super2", "super2@example.test", "SUPER_ADMIN", true))
                    .isInstanceOf(SQLException.class);
            assertThatThrownBy(() ->
                    insertAdmin(connection, "super3", "super3@example.test", "SUPER_ADMIN", false))
                    .isInstanceOf(SQLException.class);

            // Solo un ADMIN_PRIMARY activo; los inactivos pueden coexistir para
            // conservar la auditoría y permitir un reemplazo.
            insertAdmin(connection, "primary1", "primary1@example.test", "ADMIN_PRIMARY", true);
            assertThatThrownBy(() ->
                    insertAdmin(connection, "primary2", "primary2@example.test", "ADMIN_PRIMARY", true))
                    .isInstanceOf(SQLException.class);

            insertAdmin(connection, "primary2", "primary2@example.test", "ADMIN_PRIMARY", false);
            setActive(connection, "primary1", false);
            insertAdmin(connection, "primary3", "primary3@example.test", "ADMIN_PRIMARY", true);
            assertThat(count(connection,
                    "select count(*) from admin_user "
                            + "where role_code = 'ADMIN_PRIMARY' and active"))
                    .isEqualTo(1);

            // Usuario y correo únicos sin distinguir mayúsculas.
            insertAdmin(connection, "editor1", "editor1@example.test", "EDITOR", true);
            assertThatThrownBy(() ->
                    insertAdmin(connection, "EDITOR1", "editor1b@example.test", "EDITOR", true))
                    .isInstanceOf(SQLException.class);
            assertThatThrownBy(() ->
                    insertAdmin(connection, "editor2", "EDITOR1@EXAMPLE.TEST", "EDITOR", true))
                    .isInstanceOf(SQLException.class);
        }
    }

    private static long count(Connection connection, String sql) throws SQLException {
        try (Statement statement = connection.createStatement();
             ResultSet resultSet = statement.executeQuery(sql)) {
            resultSet.next();
            return resultSet.getLong(1);
        }
    }

    private static void insertAdmin(
            Connection connection,
            String username,
            String email,
            String roleCode,
            boolean active
    ) throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(
                """
                insert into admin_user(username, email, password_hash, role_code, active)
                values (?, ?, 'test-hash', ?, ?)
                """
        )) {
            statement.setString(1, username);
            statement.setString(2, email);
            statement.setString(3, roleCode);
            statement.setBoolean(4, active);
            statement.executeUpdate();
        }
    }

    private static void setActive(Connection connection, String username, boolean active)
            throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(
                "update admin_user set active = ? where username = ?"
        )) {
            statement.setBoolean(1, active);
            statement.setString(2, username);
            statement.executeUpdate();
        }
    }
}
