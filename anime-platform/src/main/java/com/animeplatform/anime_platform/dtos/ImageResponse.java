package com.animeplatform.anime_platform.dtos;

import com.animeplatform.anime_platform.models.enums.ImageType;

public record ImageResponse(
        Long id,
        ImageType imageType,
        String url,
        Integer width,
        Integer height,
        String altText,
        Integer sortOrder
) {
}
