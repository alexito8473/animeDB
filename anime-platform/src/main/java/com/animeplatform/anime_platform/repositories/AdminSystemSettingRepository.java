package com.animeplatform.anime_platform.repositories;

import com.animeplatform.anime_platform.models.AdminSystemSetting;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

@Repository
public interface AdminSystemSettingRepository extends JpaRepository<AdminSystemSetting, String> {
}
