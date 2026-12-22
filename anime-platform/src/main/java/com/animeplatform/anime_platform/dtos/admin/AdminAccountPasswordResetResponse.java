package com.animeplatform.anime_platform.dtos.admin;

public record AdminAccountPasswordResetResponse(
        AdminAccountResponse account,
        String password,
        String mode
) {
}
