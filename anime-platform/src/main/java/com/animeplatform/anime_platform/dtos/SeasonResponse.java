package com.animeplatform.anime_platform.dtos;

import java.util.List;

public record SeasonResponse(
        Long id,
        Integer seasonNumber,
        String title,
        String synopsis,
        Integer releaseYear,
        String posterUrl,
        String backdropUrl,
        long episodeCount,
        List<EpisodeResponse> episodes
) {
}
