package com.animeplatform.anime_platform.dtos;

public record SeasonImageSet(
        ImageResponse poster,
        ImageResponse backdrop
) {
    public static SeasonImageSet empty() {
        return new SeasonImageSet(null, null);
    }
}
