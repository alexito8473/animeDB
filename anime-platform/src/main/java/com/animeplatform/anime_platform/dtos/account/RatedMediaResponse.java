package com.animeplatform.anime_platform.dtos.account;

import com.animeplatform.anime_platform.dtos.MediaSummaryResponse;

import java.time.OffsetDateTime;

public record RatedMediaResponse(
        MediaSummaryResponse media,
        int rating,
        OffsetDateTime ratedAt
) {
}
