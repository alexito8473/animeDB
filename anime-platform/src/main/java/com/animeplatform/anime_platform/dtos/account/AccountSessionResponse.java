package com.animeplatform.anime_platform.dtos.account;

import java.time.OffsetDateTime;

public record AccountSessionResponse(
        Long id,
        String email,
        String name,
        OffsetDateTime createdAt,
        OffsetDateTime lastLoginAt
) {
}
