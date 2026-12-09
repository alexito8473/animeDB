package com.animeplatform.anime_platform.services.account.recommendation;

import com.animeplatform.anime_platform.dtos.account.RecommendationResponse;
import com.animeplatform.anime_platform.models.Account;

import java.util.List;

public interface AccountRecommendationService {

    List<RecommendationResponse> recommendations(Account account, int limit);
}
