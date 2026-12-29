package com.animeplatform.anime_platform.dtos;

public record LatestSeasonResponse(
        Long mediaId,
        String mediaSlug,
        String mediaTitle,
        Integer seasonNumber,
        String seasonTitle,
        String posterUrl,
        String backdropUrl,
        Integer releaseYear,
        long episodeCount
) {
}
