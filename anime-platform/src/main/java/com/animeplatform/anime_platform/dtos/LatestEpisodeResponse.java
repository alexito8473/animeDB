package com.animeplatform.anime_platform.dtos;

import java.time.LocalDate;

public record LatestEpisodeResponse(
        Long mediaId,
        String mediaSlug,
        String mediaTitle,
        Integer seasonNumber,
        Integer episodeNumber,
        String title,
        String thumbnailUrl,
        String backdropUrl,
        String posterUrl,
        Integer durationSeconds,
        LocalDate airDate,
        long videoCount
) {
}
