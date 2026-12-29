package com.animeplatform.anime_platform.dtos;

public record CatalogStatsResponse(
        long total,
        long anime,
        long series,
        long movies,
        long others
) {
}
