package com.animeplatform.anime_platform.services.admin.adminSetting;

import com.animeplatform.anime_platform.models.AdminSystemSetting;
import com.animeplatform.anime_platform.repositories.AdminSystemSettingRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Optional;

public interface AdminSettingsService {

    String PRIMARY_TOKEN_HASH = "primary_registration.token_hash";
    String PRIMARY_COMPLETED = "primary_registration.completed";
    String BOOTSTRAP_VERSION = "bootstrap.version";

    Optional<String> get(String key);
    void set(String key, String value);
    void delete(String key);
    boolean getBoolean(String key, boolean defaultValue);
}
