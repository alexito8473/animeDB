package com.animeplatform.anime_platform.dtos;

import com.animeplatform.anime_platform.models.enums.SourceType;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

public record VideoSourceRequest(
        @Size(max = 100) String label,
        @NotNull SourceType sourceType,
        @NotBlank String url,
        @Size(max = 150) String mimeType,
        @Size(max = 20) String quality,
        @Size(max = 10) String audioLanguage,
        Boolean primary,
        @Min(0) Long sizeBytes,
        @Min(1) Integer durationSeconds
) {
}
