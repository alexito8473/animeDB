package com.animeplatform.anime_platform.repositories;

import com.animeplatform.anime_platform.models.AdminRole;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface AdminRoleRepository extends JpaRepository<AdminRole, String> {

    Optional<AdminRole> findByCode(String code);

    List<AdminRole> findAllByOrderByLevelDesc();
}
