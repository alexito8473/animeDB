package com.animeplatform.anime_platform.dtos;

public record ProfileImageSet(
        ImageResponse avatar
) {
    public static ProfileImageSet empty() {
        return new ProfileImageSet(null);
    }
}
