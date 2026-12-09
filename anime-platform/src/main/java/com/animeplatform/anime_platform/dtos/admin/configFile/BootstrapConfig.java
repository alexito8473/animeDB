package com.animeplatform.anime_platform.dtos.admin.configFile;

public record BootstrapConfig(
        int version,
        SuperAdmin superAdmin,
        PrimaryRegistration primaryRegistration
) {
}