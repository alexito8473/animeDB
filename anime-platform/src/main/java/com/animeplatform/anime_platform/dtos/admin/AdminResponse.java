package com.animeplatform.anime_platform.dtos.admin;

import java.time.OffsetDateTime;

public record AdminResponse(
        Long id,
        String username,
        String email,
        String displayName,
        String roleCode,
        String roleName,
        int roleLevel,
        boolean active,
        boolean mustChangePassword,
        int failedLoginAttempts,
        OffsetDateTime lockedUntil,
        OffsetDateTime lastLoginAt,
        OffsetDateTime createdAt
) {
}
