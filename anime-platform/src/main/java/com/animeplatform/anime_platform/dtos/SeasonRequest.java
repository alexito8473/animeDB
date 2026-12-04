package com.animeplatform.anime_platform.dtos;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

public record SeasonRequest(
        @NotNull @Min(1) Integer seasonNumber,
        @Size(max = 250) String title,
        String synopsis,
        @Min(1900) @Max(2200) Integer releaseYear
) {
}
