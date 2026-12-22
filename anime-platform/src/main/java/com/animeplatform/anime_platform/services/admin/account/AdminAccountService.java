package com.animeplatform.anime_platform.services.admin.account;

import com.animeplatform.anime_platform.dtos.MediaSummaryResponse;
import com.animeplatform.anime_platform.dtos.account.AccountSummaryResponse;
import com.animeplatform.anime_platform.dtos.account.RatedMediaResponse;
import com.animeplatform.anime_platform.dtos.account.WatchProgressResponse;
import com.animeplatform.anime_platform.dtos.admin.AdminAccountForcePasswordChangeRequest;
import com.animeplatform.anime_platform.dtos.admin.AdminAccountPasswordResetRequest;
import com.animeplatform.anime_platform.dtos.admin.AdminAccountPasswordResetResponse;
import com.animeplatform.anime_platform.dtos.admin.AdminAccountResponse;
import com.animeplatform.anime_platform.dtos.admin.AdminAccountSummaryResponse;
import com.animeplatform.anime_platform.dtos.admin.AdminAccountUpdateRequest;
import com.animeplatform.anime_platform.models.enums.AccountStatus;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;

import java.util.List;

public interface AdminAccountService {

    Page<AdminAccountSummaryResponse> list(
            String search,
            AccountStatus status,
            Pageable pageable
    );

    AdminAccountResponse get(Long id);

    AdminAccountResponse update(Long id, AdminAccountUpdateRequest request);

    AdminAccountResponse suspend(Long id);

    AdminAccountResponse reactivate(Long id);

    AdminAccountResponse delete(Long id);

    AdminAccountPasswordResetResponse resetPassword(Long id, AdminAccountPasswordResetRequest request);

    AdminAccountResponse forcePasswordChange(Long id, AdminAccountForcePasswordChangeRequest request);

    AdminAccountResponse revokeSessions(Long id);

    AccountSummaryResponse summary(Long id);

    List<MediaSummaryResponse> favorites(Long id);

    List<RatedMediaResponse> ratings(Long id);

    List<WatchProgressResponse> history(Long id, int limit);

    List<WatchProgressResponse> continueWatching(Long id, int limit);
}
