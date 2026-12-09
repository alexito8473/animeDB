package com.animeplatform.anime_platform.dtos.account;

public record AccountSummaryResponse(
        Long accountId,
        String name,
        String email,
        long favorites,
        long mediaRatings,
        long episodesCompleted,
        long inProgress
) {
}
