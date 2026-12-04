package com.animeplatform.anime_platform.dtos;

import com.animeplatform.anime_platform.models.enums.MediaCategory;
import com.animeplatform.anime_platform.models.enums.MediaFormat;
import com.animeplatform.anime_platform.models.enums.MediaStatus;

public record MediaSummaryResponse(
        Long id,
        String title,
        String slug,
        MediaCategory category,
        MediaFormat format,
        MediaStatus status,
        Integer releaseYear,
        Integer minAge,
        Integer durationMinutes,
        Integer episodeDurationMinutes,
        boolean featured,
        String posterUrl,
        String backdropUrl
) {
}
