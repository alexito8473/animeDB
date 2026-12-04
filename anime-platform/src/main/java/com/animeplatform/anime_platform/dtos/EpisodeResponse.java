package com.animeplatform.anime_platform.dtos;

import com.animeplatform.anime_platform.models.enums.EpisodeStatus;

import java.time.LocalDate;
import java.util.List;

public record EpisodeResponse(
        Long id,
        Integer episodeNumber,
        String title,
        String synopsis,
        Integer durationSeconds,
        LocalDate airDate,
        EpisodeStatus status,
        String thumbnailUrl,
        List<VideoSourceResponse> videos
) {
}
