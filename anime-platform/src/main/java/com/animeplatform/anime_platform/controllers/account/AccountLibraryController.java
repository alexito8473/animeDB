package com.animeplatform.anime_platform.controllers.account;

import com.animeplatform.anime_platform.dtos.account.AccountProgressRequest;
import com.animeplatform.anime_platform.dtos.account.FavoriteRequest;
import com.animeplatform.anime_platform.dtos.account.MediaUserStateResponse;
import com.animeplatform.anime_platform.dtos.account.RatingRequest;
import com.animeplatform.anime_platform.dtos.account.WatchedRequest;
import com.animeplatform.anime_platform.models.Account;
import com.animeplatform.anime_platform.services.account.library.AccountLibraryService;
import com.animeplatform.anime_platform.services.account.session.AccountSessionService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/account")
@RequiredArgsConstructor
public class AccountLibraryController {

    private final AccountSessionService sessionService;
    private final AccountLibraryService libraryService;

    @GetMapping("/media/{slug}/state")
    public MediaUserStateResponse state(
            @PathVariable String slug,
            HttpServletRequest request
    ) {
        Account account = sessionService.requireAccount(request);
        return libraryService.getState(account, slug);
    }

    @PutMapping("/media/{slug}/favorite")
    public MediaUserStateResponse favorite(
            @PathVariable String slug,
            @Valid @RequestBody FavoriteRequest requestBody,
            HttpServletRequest request
    ) {
        Account account = sessionService.requireAccount(request);
        return libraryService.setFavorite(account, slug, requestBody.favorite());
    }

    @PutMapping("/media/{slug}/rating")
    public MediaUserStateResponse rating(
            @PathVariable String slug,
            @Valid @RequestBody RatingRequest requestBody,
            HttpServletRequest request
    ) {
        Account account = sessionService.requireAccount(request);
        return libraryService.setMediaRating(account, slug, requestBody.rating());
    }

    @PutMapping("/media/{slug}/watched")
    public MediaUserStateResponse watched(
            @PathVariable String slug,
            @Valid @RequestBody WatchedRequest requestBody,
            HttpServletRequest request
    ) {
        Account account = sessionService.requireAccount(request);
        return libraryService.setMediaWatched(account, slug, requestBody.watched());
    }

    @PutMapping("/media/{slug}/seasons/{seasonNumber}/watched")
    public MediaUserStateResponse seasonWatched(
            @PathVariable String slug,
            @PathVariable int seasonNumber,
            @Valid @RequestBody WatchedRequest requestBody,
            HttpServletRequest request
    ) {
        Account account = sessionService.requireAccount(request);
        return libraryService.setSeasonWatched(account, slug, seasonNumber, requestBody.watched());
    }

    @PutMapping("/episodes/{episodeId}/watched")
    public MediaUserStateResponse episodeWatched(
            @PathVariable Long episodeId,
            @Valid @RequestBody WatchedRequest requestBody,
            HttpServletRequest request
    ) {
        Account account = sessionService.requireAccount(request);
        return libraryService.setEpisodeWatched(account, episodeId, requestBody.watched());
    }

    @PutMapping("/episodes/{episodeId}/rating")
    public MediaUserStateResponse episodeRating(
            @PathVariable Long episodeId,
            @Valid @RequestBody RatingRequest requestBody,
            HttpServletRequest request
    ) {
        Account account = sessionService.requireAccount(request);
        return libraryService.setEpisodeRating(account, episodeId, requestBody.rating());
    }

    @PutMapping("/progress")
    public MediaUserStateResponse progress(
            @Valid @RequestBody AccountProgressRequest requestBody,
            HttpServletRequest request
    ) {
        Account account = sessionService.requireAccount(request);
        return libraryService.updateProgress(account, requestBody);
    }
}
