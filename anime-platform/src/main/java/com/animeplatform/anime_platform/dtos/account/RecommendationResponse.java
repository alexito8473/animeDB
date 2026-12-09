package com.animeplatform.anime_platform.dtos.account;

import com.animeplatform.anime_platform.dtos.MediaSummaryResponse;

import java.util.List;

public record RecommendationResponse(
        MediaSummaryResponse media,
        double score,
        List<String> matchedGenres,
        String reason
) {
}
