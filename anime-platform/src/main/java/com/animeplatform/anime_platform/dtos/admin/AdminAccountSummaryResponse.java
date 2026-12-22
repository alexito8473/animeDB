package com.animeplatform.anime_platform.dtos.admin;

import com.animeplatform.anime_platform.models.enums.AccountStatus;

import java.time.OffsetDateTime;

public record AdminAccountSummaryResponse(
        Long id,
        String email,
        String accountName,
        AccountStatus status,
        boolean emailVerified,
        boolean mustChangePassword,
        OffsetDateTime lastLoginAt,
        OffsetDateTime createdAt
) {
}
