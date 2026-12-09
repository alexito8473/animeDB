package com.animeplatform.anime_platform.controllers.account;

import com.animeplatform.anime_platform.dtos.MediaSummaryResponse;
import com.animeplatform.anime_platform.dtos.account.AccountSummaryResponse;
import com.animeplatform.anime_platform.dtos.account.RatedMediaResponse;
import com.animeplatform.anime_platform.dtos.account.WatchProgressResponse;
import com.animeplatform.anime_platform.models.Account;
import com.animeplatform.anime_platform.services.account.dashboard.AccountDashboardService;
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
public class AccountDashboardController {

    private final AccountSessionService sessionService;
    private final AccountDashboardService dashboardService;

    @GetMapping("/summary")
    public AccountSummaryResponse summary(HttpServletRequest request) {
        Account account = sessionService.requireAccount(request);
        return dashboardService.summary(account);
    }

    @GetMapping("/favorites")
    public List<MediaSummaryResponse> favorites(HttpServletRequest request) {
        Account account = sessionService.requireAccount(request);
        return dashboardService.favorites(account);
    }

    @GetMapping("/ratings")
    public List<RatedMediaResponse> ratings(HttpServletRequest request) {
        Account account = sessionService.requireAccount(request);
        return dashboardService.ratings(account);
    }

    @GetMapping("/continue-watching")
    public List<WatchProgressResponse> continueWatching(
            @RequestParam(defaultValue = "12") int limit,
            HttpServletRequest request
    ) {
        Account account = sessionService.requireAccount(request);
        return dashboardService.continueWatching(account, limit);
    }

    @GetMapping("/history")
    public List<WatchProgressResponse> history(
            @RequestParam(defaultValue = "50") int limit,
            HttpServletRequest request
    ) {
        Account account = sessionService.requireAccount(request);
        return dashboardService.history(account, limit);
    }
}
