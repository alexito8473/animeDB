package com.animeplatform.anime_platform.controllers.admin;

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
import com.animeplatform.anime_platform.dtos.admin.PageResponse;
import com.animeplatform.anime_platform.models.enums.AccountStatus;
import com.animeplatform.anime_platform.services.admin.account.AdminAccountService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/admin/accounts")
@RequiredArgsConstructor
@PreAuthorize("hasAuthority('ACCOUNT_MANAGE')")
public class AdminAccountsController {

    private final AdminAccountService accountService;

    @GetMapping
    public PageResponse<AdminAccountSummaryResponse> list(
            @RequestParam(required = false) String search,
            @RequestParam(required = false) AccountStatus status,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size
    ) {
        int safeSize = Math.min(Math.max(size, 1), 100);
        Page<AdminAccountSummaryResponse> result = accountService.list(
                search,
                status,
                PageRequest.of(
                        Math.max(page, 0),
                        safeSize,
                        Sort.by(Sort.Direction.DESC, "createdAt")
                )
        );
        return PageResponse.from(result, account -> account);
    }

    @GetMapping("/{id}")
    public AdminAccountResponse get(@PathVariable Long id) {
        return accountService.get(id);
    }

    @PutMapping("/{id}")
    public AdminAccountResponse update(
            @PathVariable Long id,
            @Valid @RequestBody AdminAccountUpdateRequest request
    ) {
        return accountService.update(id, request);
    }

    @PostMapping("/{id}/suspend")
    public AdminAccountResponse suspend(@PathVariable Long id) {
        return accountService.suspend(id);
    }

    @PostMapping("/{id}/reactivate")
    public AdminAccountResponse reactivate(@PathVariable Long id) {
        return accountService.reactivate(id);
    }

    @DeleteMapping("/{id}")
    public AdminAccountResponse delete(@PathVariable Long id) {
        return accountService.delete(id);
    }

    @PostMapping("/{id}/reset-password")
    public AdminAccountPasswordResetResponse resetPassword(
            @PathVariable Long id,
            @Valid @RequestBody AdminAccountPasswordResetRequest request
    ) {
        return accountService.resetPassword(id, request);
    }

    @PostMapping("/{id}/force-password-change")
    public AdminAccountResponse forcePasswordChange(
            @PathVariable Long id,
            @Valid @RequestBody AdminAccountForcePasswordChangeRequest request
    ) {
        return accountService.forcePasswordChange(id, request);
    }

    @PostMapping("/{id}/revoke-sessions")
    public AdminAccountResponse revokeSessions(@PathVariable Long id) {
        return accountService.revokeSessions(id);
    }

    @GetMapping("/{id}/summary")
    public AccountSummaryResponse summary(@PathVariable Long id) {
        return accountService.summary(id);
    }

    @GetMapping("/{id}/favorites")
    public List<MediaSummaryResponse> favorites(@PathVariable Long id) {
        return accountService.favorites(id);
    }

    @GetMapping("/{id}/ratings")
    public List<RatedMediaResponse> ratings(@PathVariable Long id) {
        return accountService.ratings(id);
    }

    @GetMapping("/{id}/history")
    public List<WatchProgressResponse> history(
            @PathVariable Long id,
            @RequestParam(defaultValue = "50") int limit
    ) {
        return accountService.history(id, limit);
    }

    @GetMapping("/{id}/continue-watching")
    public List<WatchProgressResponse> continueWatching(
            @PathVariable Long id,
            @RequestParam(defaultValue = "12") int limit
    ) {
        return accountService.continueWatching(id, limit);
    }
}
