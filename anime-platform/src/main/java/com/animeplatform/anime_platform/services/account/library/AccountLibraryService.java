package com.animeplatform.anime_platform.services.account.library;

import com.animeplatform.anime_platform.dtos.account.AccountProgressRequest;
import com.animeplatform.anime_platform.dtos.account.MediaUserStateResponse;
import com.animeplatform.anime_platform.models.Account;

public interface AccountLibraryService {

    MediaUserStateResponse getState(Account account, String mediaSlug);

    MediaUserStateResponse setFavorite(Account account, String mediaSlug, boolean favorite);

    MediaUserStateResponse setMediaRating(Account account, String mediaSlug, Integer rating);

    MediaUserStateResponse setMediaWatched(Account account, String mediaSlug, boolean watched);

    MediaUserStateResponse setSeasonWatched(
            Account account,
            String mediaSlug,
            int seasonNumber,
            boolean watched
    );

    MediaUserStateResponse setEpisodeWatched(Account account, Long episodeId, boolean watched);

    MediaUserStateResponse setEpisodeRating(Account account, Long episodeId, Integer rating);

    MediaUserStateResponse updateProgress(Account account, AccountProgressRequest request);
}
