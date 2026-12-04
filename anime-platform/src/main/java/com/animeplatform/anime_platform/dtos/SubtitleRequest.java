package com.animeplatform.anime_platform.dtos;

import com.animeplatform.anime_platform.models.enums.SubtitleFormat;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

public record SubtitleRequest(
        @NotBlank @Size(max = 10) String languageCode,
        @Size(max = 100) String label,
        @NotNull SubtitleFormat format,
        @NotBlank String url,
        Boolean defaultSubtitle
) {
}
