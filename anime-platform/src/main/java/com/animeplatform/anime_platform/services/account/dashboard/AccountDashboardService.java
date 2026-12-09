package com.animeplatform.anime_platform.services.account.dashboard;

import com.animeplatform.anime_platform.dtos.MediaSummaryResponse;
import com.animeplatform.anime_platform.dtos.account.AccountSummaryResponse;
import com.animeplatform.anime_platform.dtos.account.RatedMediaResponse;
import com.animeplatform.anime_platform.dtos.account.WatchProgressResponse;
import com.animeplatform.anime_platform.models.Account;

import java.util.List;

public interface AccountDashboardService {

    AccountSummaryResponse summary(Account account);

    List<MediaSummaryResponse> favorites(Account account);

    List<RatedMediaResponse> ratings(Account account);

    List<WatchProgressResponse> continueWatching(Account account, int limit);

    List<WatchProgressResponse> history(Account account, int limit);
}
