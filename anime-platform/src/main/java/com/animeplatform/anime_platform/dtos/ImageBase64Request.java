package com.animeplatform.anime_platform.dtos;

import com.animeplatform.anime_platform.models.enums.ImageOwnerType;
import com.animeplatform.anime_platform.models.enums.ImageType;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

public record ImageBase64Request(
        @NotNull ImageOwnerType ownerType,
        @NotNull Long ownerId,
        @NotNull ImageType imageType,
        Integer sortOrder,
        @Size(max = 255) String altText,
        @Size(max = 100) String mimeType,
        @NotBlank String data
) {
}
