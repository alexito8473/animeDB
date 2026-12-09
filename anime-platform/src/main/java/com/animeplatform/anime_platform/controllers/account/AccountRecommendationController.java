package com.animeplatform.anime_platform.controllers.account;

import com.animeplatform.anime_platform.dtos.account.RecommendationResponse;
import com.animeplatform.anime_platform.models.Account;
import com.animeplatform.anime_platform.services.account.recommendation.AccountRecommendationService;
import com.animeplatform.anime_platform.services.account.session.AccountSessionService;
import jakarta.servlet.http.HttpServletRequest;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/account")
@RequiredArgsConstructor
public class AccountRecommendationController {

    private final AccountSessionService sessionService;
    private final AccountRecommendationService recommendationService;

    @GetMapping("/recommendations")
    public List<RecommendationResponse> recommendations(
            @RequestParam(defaultValue = "18") int limit,
            HttpServletRequest request
    ) {
        Account account = sessionService.requireAccount(request);
        return recommendationService.recommendations(account, limit);
    }
}
