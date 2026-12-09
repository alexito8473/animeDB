package com.animeplatform.anime_platform.services.account.profile;

import com.animeplatform.anime_platform.models.Account;
import com.animeplatform.anime_platform.models.Profile;
import com.animeplatform.anime_platform.repositories.ProfileRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Optional;

@Service
@RequiredArgsConstructor
public class AccountProfileServiceImpl implements AccountProfileService {

    private final ProfileRepository profileRepository;

    @Override
    @Transactional(readOnly = true)
    public Optional<Profile> findDefault(Account account) {
        if (account == null || account.getId() == null) {
            return Optional.empty();
        }
        List<Profile> profiles = profileRepository.findByAccountIdOrderByNameAsc(account.getId());
        return profiles.stream().findFirst();
    }

    @Override
    @Transactional
    public Profile getOrCreateDefault(Account account) {
        Optional<Profile> existing = findDefault(account);
        if (existing.isPresent()) {
            return existing.get();
        }

        Profile profile = new Profile();
        profile.setAccount(account);
        profile.setName(defaultName(account));
        profile.setKids(false);
        profile.setLanguage("es");
        return profileRepository.save(profile);
    }

    private String defaultName(Account account) {
        String name = account.getAccountName();
        if (name == null || name.isBlank()) {
            String email = account.getEmail();
            name = email != null && email.contains("@")
                    ? email.substring(0, email.indexOf('@'))
                    : "Usuario";
        }

        name = name.trim();
        if (name.isBlank()) {
            name = "Usuario";
        }
        return name.length() <= 80 ? name : name.substring(0, 80);
    }
}
