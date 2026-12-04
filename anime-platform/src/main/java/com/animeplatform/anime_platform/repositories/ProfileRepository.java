package com.animeplatform.anime_platform.repositories;

import com.animeplatform.anime_platform.models.Profile;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface ProfileRepository extends JpaRepository<Profile, Long> {

    List<Profile> findByAccountIdOrderByNameAsc(Long accountId);

    Optional<Profile> findByIdAndAccountId(Long id, Long accountId);
}
