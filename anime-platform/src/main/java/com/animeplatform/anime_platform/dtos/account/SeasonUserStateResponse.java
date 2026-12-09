package com.animeplatform.anime_platform.dtos.account;

public record SeasonUserStateResponse(
        Integer seasonNumber,
        boolean watched
) {
}
