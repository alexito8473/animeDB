package com.animeplatform.anime_platform.dtos;

import com.animeplatform.anime_platform.models.enums.SourceType;

import java.util.List;

public record VideoSourceResponse(
        Long id,
        String label,
        SourceType sourceType,
        String quality,
        String audioLanguage,
        String mimeType,
        boolean primary,
        String streamUrl,
        Integer durationSeconds,
        Long sizeBytes,
        List<SubtitleResponse> subtitles
) {
}
