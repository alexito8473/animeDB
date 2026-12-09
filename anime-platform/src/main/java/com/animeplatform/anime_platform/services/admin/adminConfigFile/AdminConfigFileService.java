package com.animeplatform.anime_platform.services.admin.adminConfigFile;

import com.animeplatform.anime_platform.dtos.admin.configFile.BootstrapConfig;
import com.animeplatform.anime_platform.dtos.admin.configFile.PrimaryRegistration;

import java.nio.file.Path;
import java.util.Optional;


public interface AdminConfigFileService {

    String FILE_NAME = "bootstrap-admin.json";

    Path configFile();

    Path configDirectory();

    Optional<BootstrapConfig> read();

    void write(BootstrapConfig config);


    void updateSuperAdmin(String username, String email, String password);

    void updatePrimaryRegistration(boolean completed, String token);

    static BootstrapConfig emptyConfig() {
        return new BootstrapConfig(
                1,
                null,
                new PrimaryRegistration(false, null)
        );
    }
}
