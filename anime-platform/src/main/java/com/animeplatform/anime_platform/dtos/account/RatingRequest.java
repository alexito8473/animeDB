package com.animeplatform.anime_platform.dtos.account;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;

public record RatingRequest(
        @Min(value = 1, message = "La valoración mínima es 1")
        @Max(value = 5, message = "La valoración máxima es 5")
        Integer rating
) {
}
