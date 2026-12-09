package com.animeplatform.anime_platform.dtos.account;

import java.time.OffsetDateTime;

public record WatchProgressResponse(
        Long mediaId,
        String mediaTitle,
        String mediaSlug,
        String posterUrl,
        Long episodeId,
        Integer seasonNumber,
        Integer episodeNumber,
        String episodeTitle,
        int positionSeconds,
        Integer durationSeconds,
        boolean completed,
        int percent,
        OffsetDateTime updatedAt
) {
}
