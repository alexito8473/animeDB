package com.animeplatform.anime_platform.dtos;

import com.animeplatform.anime_platform.models.enums.UpcomingReleaseType;

import java.time.LocalDate;

public record UpcomingReleaseResponse(
        UpcomingReleaseType type,
        Long mediaId,
        String mediaSlug,
        String mediaTitle,
        Integer seasonNumber,
        Integer episodeNumber,
        String title,
        String imageUrl,
        String backdropUrl,
        LocalDate airDate,
        Integer releaseYear
) {
}
