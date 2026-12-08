package com.animeplatform.anime_platform.services.admin;

import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import tools.jackson.databind.DeserializationFeature;
import tools.jackson.databind.SerializationFeature;
import tools.jackson.databind.json.JsonMapper;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.AtomicMoveNotSupportedException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardCopyOption;
import java.nio.file.StandardOpenOption;
import java.nio.file.attribute.PosixFilePermissions;
import java.util.Optional;

/**
 * Gestiona el archivo de recuperación del superadministrador y el token de
 * autorregistro del ADMIN_PRIMARY.
 *
 * El archivo se guarda en texto plano con permisos 600 (700 la carpeta) para
 * que la recuperación sea sencilla. Nunca se sirve desde la web.
 */
@Slf4j
@Service
public class AdminConfigFileService {

    private static final String FILE_NAME = "bootstrap-admin.json";

    private final Path configDirectory;
    private final Path configFile;
    private final JsonMapper jsonMapper = JsonMapper.builder()
            .enable(SerializationFeature.INDENT_OUTPUT)
            .disable(DeserializationFeature.FAIL_ON_UNKNOWN_PROPERTIES)
            .build();

    public AdminConfigFileService(@Value("${app.admin.config-dir:.confg}") String configDir) {
        this.configDirectory = Paths.get(configDir).toAbsolutePath().normalize();
        this.configFile = configDirectory.resolve(FILE_NAME);
    }

    public Path configFile() {
        return configFile;
    }

    public Path configDirectory() {
        return configDirectory;
    }

    public synchronized Optional<BootstrapConfig> read() {
        if (!Files.exists(configFile)) {
            return Optional.empty();
        }
        try {
            String json = Files.readString(configFile, StandardCharsets.UTF_8);
            if (json.isBlank()) {
                return Optional.empty();
            }
            return Optional.of(jsonMapper.readValue(json, BootstrapConfig.class));
        } catch (Exception ex) {
            log.warn("No se pudo leer {}: {}", configFile, ex.getMessage());
            return Optional.empty();
        }
    }

    public synchronized void write(BootstrapConfig config) {
        try {
            Files.createDirectories(configDirectory);
            setPermissions(configDirectory, "rwx------");

            Path temporary = Files.createTempFile(configDirectory, ".bootstrap-admin-", ".tmp");
            Files.writeString(
                    temporary,
                    jsonMapper.writeValueAsString(config),
                    StandardCharsets.UTF_8,
                    StandardOpenOption.TRUNCATE_EXISTING
            );
            setPermissions(temporary, "rw-------");

            try {
                Files.move(
                        temporary,
                        configFile,
                        StandardCopyOption.REPLACE_EXISTING,
                        StandardCopyOption.ATOMIC_MOVE
                );
            } catch (AtomicMoveNotSupportedException ex) {
                Files.move(temporary, configFile, StandardCopyOption.REPLACE_EXISTING);
            }
            setPermissions(configFile, "rw-------");
            log.info("Archivo de recuperación de administradores actualizado en {}", configFile);
        } catch (IOException ex) {
            throw new IllegalStateException("No se pudo escribir el archivo de recuperación " + configFile, ex);
        }
    }

    public synchronized void updateSuperAdmin(String username, String email, String password) {
        BootstrapConfig current = read().orElseGet(AdminConfigFileService::emptyConfig);
        PrimaryRegistration primary = current.primaryRegistration() == null
                ? new PrimaryRegistration(false, null)
                : current.primaryRegistration();

        write(new BootstrapConfig(
                1,
                new SuperAdmin(username, email, password),
                primary
        ));
    }

    public synchronized void updatePrimaryRegistration(boolean completed, String token) {
        BootstrapConfig current = read().orElseGet(AdminConfigFileService::emptyConfig);
        SuperAdmin superAdmin = current.superAdmin() == null
                ? new SuperAdmin("admin", "admin@animedb.local", null)
                : current.superAdmin();

        write(new BootstrapConfig(
                1,
                superAdmin,
                new PrimaryRegistration(completed, token)
        ));
    }

    public static BootstrapConfig emptyConfig() {
        return new BootstrapConfig(
                1,
                null,
                new PrimaryRegistration(false, null)
        );
    }

    private void setPermissions(Path path, String permissions) {
        try {
            Files.setPosixFilePermissions(path, PosixFilePermissions.fromString(permissions));
        } catch (UnsupportedOperationException | IOException ex) {
            // Windows y algunos sistemas de archivos no soportan permisos POSIX.
            log.debug("No se pudieron aplicar permisos {} a {}: {}", permissions, path, ex.getMessage());
        }
    }

    public record BootstrapConfig(
            int version,
            SuperAdmin superAdmin,
            PrimaryRegistration primaryRegistration
    ) {
    }

    public record SuperAdmin(
            String username,
            String email,
            String password
    ) {
    }

    public record PrimaryRegistration(
            boolean completed,
            String token
    ) {
    }
}
