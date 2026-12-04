package com.animeplatform.anime_platform.dtos;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record GenreRequest(
        @NotBlank @Size(max = 100) String name,
        @Size(max = 120) String slug,
        String description
) {
}
