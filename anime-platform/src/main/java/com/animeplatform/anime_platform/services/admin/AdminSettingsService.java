package com.animeplatform.anime_platform.services.admin;

import com.animeplatform.anime_platform.models.AdminSystemSetting;
import com.animeplatform.anime_platform.repositories.AdminSystemSettingRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Optional;

@Service
@RequiredArgsConstructor
public class AdminSettingsService {

    public static final String PRIMARY_TOKEN_HASH = "primary_registration.token_hash";
    public static final String PRIMARY_COMPLETED = "primary_registration.completed";
    public static final String BOOTSTRAP_VERSION = "bootstrap.version";

    private final AdminSystemSettingRepository repository;

    @Transactional(readOnly = true)
    public Optional<String> get(String key) {
        return repository.findById(key).map(AdminSystemSetting::getValue);
    }

    @Transactional
    public void set(String key, String value) {
        AdminSystemSetting setting = repository.findById(key).orElseGet(() -> {
            AdminSystemSetting created = new AdminSystemSetting();
            created.setKey(key);
            return created;
        });
        setting.setValue(value);
        repository.save(setting);
    }

    @Transactional
    public void delete(String key) {
        repository.deleteById(key);
    }

    @Transactional(readOnly = true)
    public boolean getBoolean(String key, boolean defaultValue) {
        return get(key).map(Boolean::parseBoolean).orElse(defaultValue);
    }
}
