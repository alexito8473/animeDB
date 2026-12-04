package com.animeplatform.anime_platform.dtos;

import com.animeplatform.anime_platform.models.enums.SubtitleFormat;

public record SubtitleResponse(
        Long id,
        String languageCode,
        String label,
        SubtitleFormat format,
        String url,
        boolean defaultSubtitle
) {
}
