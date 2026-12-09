package com.animeplatform.anime_platform.services.account.profile;

import com.animeplatform.anime_platform.models.Account;
import com.animeplatform.anime_platform.models.Profile;

import java.util.Optional;

public interface AccountProfileService {

    Optional<Profile> findDefault(Account account);

    Profile getOrCreateDefault(Account account);
}
