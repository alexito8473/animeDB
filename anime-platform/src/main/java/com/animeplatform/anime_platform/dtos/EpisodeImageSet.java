package com.animeplatform.anime_platform.dtos;

public record EpisodeImageSet(
        ImageResponse thumbnail
) {
    public static EpisodeImageSet empty() {
        return new EpisodeImageSet(null);
    }
}
