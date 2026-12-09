package com.animeplatform.anime_platform.dtos.account;

import java.util.List;

public record MediaUserStateResponse(
        Long mediaId,
        boolean favorite,
        Integer rating,
        boolean watched,
        Integer positionSeconds,
        List<EpisodeUserStateResponse> episodes,
        List<SeasonUserStateResponse> seasons
) {
}
