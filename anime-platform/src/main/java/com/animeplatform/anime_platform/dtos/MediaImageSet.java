package com.animeplatform.anime_platform.dtos;

import java.util.List;

public record MediaImageSet(
        ImageResponse poster,
        ImageResponse backdrop,
        List<ImageResponse> gallery
) {
    public static MediaImageSet empty() {
        return new MediaImageSet(null, null, List.of());
    }
}
