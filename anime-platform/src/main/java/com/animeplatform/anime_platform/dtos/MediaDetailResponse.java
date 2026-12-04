package com.animeplatform.anime_platform.dtos;

import com.animeplatform.anime_platform.models.enums.Demographic;
import com.animeplatform.anime_platform.models.enums.MediaCategory;
import com.animeplatform.anime_platform.models.enums.MediaFormat;
import com.animeplatform.anime_platform.models.enums.MediaStatus;

import java.util.List;

public record MediaDetailResponse(
        Long id,
        String title,
        String originalTitle,
        String slug,
        MediaCategory category,
        MediaFormat format,
        Demographic demographic,
        String synopsis,
        Integer releaseYear,
        Integer endYear,
        MediaStatus status,
        Integer minAge,
        Integer durationMinutes,
        Integer episodeDurationMinutes,
        String country,
        String studio,
        String trailerUrl,
        boolean featured,
        String posterUrl,
        String backdropUrl,
        List<ImageResponse> gallery,
        List<GenreResponse> genres,
        List<SeasonResponse> seasons,
        List<VideoSourceResponse> videos,
        long seasonCount,
        long episodeCount
) {
}
