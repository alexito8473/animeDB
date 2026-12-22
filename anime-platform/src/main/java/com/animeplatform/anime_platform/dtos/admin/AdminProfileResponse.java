package com.animeplatform.anime_platform.dtos.admin;

import java.time.OffsetDateTime;

public record AdminProfileResponse(
        Long id,
        String name,
        boolean kids,
        Integer maxAge,
        String language,
        OffsetDateTime createdAt,
        OffsetDateTime updatedAt
) {
}
