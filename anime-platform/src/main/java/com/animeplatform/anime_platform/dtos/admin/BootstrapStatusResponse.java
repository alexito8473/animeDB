package com.animeplatform.anime_platform.dtos.admin;

public record BootstrapStatusResponse(
        boolean superAdminExists,
        boolean primaryRegistered,
        boolean primaryRegistrationOpen
) {
}
