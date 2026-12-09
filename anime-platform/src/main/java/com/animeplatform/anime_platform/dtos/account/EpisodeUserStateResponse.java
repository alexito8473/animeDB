package com.animeplatform.anime_platform.dtos.account;

public record EpisodeUserStateResponse(
        Long episodeId,
        Integer episodeNumber,
        Integer positionSeconds,
        Integer durationSeconds,
        boolean completed,
        Integer rating
) {
}
