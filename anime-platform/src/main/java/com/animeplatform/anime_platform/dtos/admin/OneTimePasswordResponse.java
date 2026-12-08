package com.animeplatform.anime_platform.dtos.admin;

public record OneTimePasswordResponse(
        AdminResponse admin,
        String password
) {
}
