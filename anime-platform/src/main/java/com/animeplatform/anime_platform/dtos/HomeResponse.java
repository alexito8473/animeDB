package com.animeplatform.anime_platform.dtos;

import java.util.List;

public record HomeResponse(
        List<MediaSummaryResponse> recent,
        List<LatestSeasonResponse> latestSeasons,
        List<LatestEpisodeResponse> latestEpisodes,
        List<UpcomingReleaseResponse> upcoming,
        CatalogStatsResponse stats
) {
}
