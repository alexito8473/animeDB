package com.animeplatform.anime_platform.dtos;

import java.time.OffsetDateTime;

public record StorageEntryResponse(
        String name,
        String path,
        boolean directory,
        long size,
        OffsetDateTime modifiedAt
) {
}
