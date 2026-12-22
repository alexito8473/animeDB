package com.animeplatform.anime_platform.dtos.account;

import java.time.OffsetDateTime;

public record AccountSessionResponse(
        Long id,
        String email,
        String name,
        boolean mustChangePassword,
        OffsetDateTime createdAt,
        OffsetDateTime lastLoginAt
) {
}
