package com.animeplatform.anime_platform.dtos;

import jakarta.validation.constraints.NotBlank;

public record StorageFolderRequest(
        @NotBlank String path
) {
}
