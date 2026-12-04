package com.animeplatform.anime_platform.dtos;

import com.animeplatform.anime_platform.models.enums.Demographic;
import com.animeplatform.anime_platform.models.enums.MediaCategory;
import com.animeplatform.anime_platform.models.enums.MediaFormat;
import com.animeplatform.anime_platform.models.enums.MediaStatus;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.util.Set;

public record MediaRequest(
        @NotNull MediaCategory category,
        @NotNull MediaFormat format,
        Demographic demographic,
        @NotBlank @Size(max = 250) String title,
        @Size(max = 250) String originalTitle,
        @Size(max = 280) String slug,
        @Size(max = 20000) String synopsis,
        @Min(1900) @Max(2200) Integer releaseYear,
        @Min(1900) @Max(2200) Integer endYear,
        MediaStatus status,
        @Min(0) @Max(18) Integer minAge,
        @Min(1) Integer durationMinutes,
        @Min(1) Integer episodeDurationMinutes,
        @Size(max = 80) String country,
        @Size(max = 150) String studio,
        String trailerUrl,
        Boolean featured,
        Set<Long> genreIds
) {
}
