package com.animeplatform.anime_platform.dtos.admin;

public record RoleResponse(
        String code,
        String name,
        int level,
        String description
) {
}
