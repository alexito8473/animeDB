package com.animeplatform.anime_platform.dtos.admin;

import com.animeplatform.anime_platform.models.enums.AccountStatus;

import java.time.OffsetDateTime;
import java.util.List;

public record AdminAccountResponse(
        Long id,
        String email,
        String accountName,
        AccountStatus status,
        boolean emailVerified,
        OffsetDateTime emailVerifiedAt,
        boolean mustChangePassword,
        OffsetDateTime passwordChangedAt,
        OffsetDateTime lastLoginAt,
        OffsetDateTime createdAt,
        OffsetDateTime updatedAt,
        List<AdminProfileResponse> profiles
) {
}
