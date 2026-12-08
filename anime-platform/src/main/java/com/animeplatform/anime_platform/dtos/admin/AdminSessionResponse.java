package com.animeplatform.anime_platform.dtos.admin;

import java.time.OffsetDateTime;
import java.util.Set;

public record AdminSessionResponse(
        Long id,
        String username,
        String email,
        String displayName,
        String roleCode,
        String roleName,
        int roleLevel,
        Set<String> permissions,
        boolean mustChangePassword,
        OffsetDateTime lastLoginAt
) {
}
