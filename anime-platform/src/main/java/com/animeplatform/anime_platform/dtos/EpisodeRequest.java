package com.animeplatform.anime_platform.dtos;

import com.animeplatform.anime_platform.models.enums.EpisodeStatus;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.time.LocalDate;

public record EpisodeRequest(
        @NotNull @Min(1) Integer episodeNumber,
        @NotBlank @Size(max = 250) String title,
        String synopsis,
        @Min(1) Integer durationSeconds,
        LocalDate airDate,
        EpisodeStatus status
) {
}
