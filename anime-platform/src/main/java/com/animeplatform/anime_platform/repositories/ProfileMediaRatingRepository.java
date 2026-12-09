package com.animeplatform.anime_platform.repositories;

import com.animeplatform.anime_platform.models.ProfileMediaRating;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface ProfileMediaRatingRepository extends JpaRepository<ProfileMediaRating, Long> {

    Optional<ProfileMediaRating> findByProfileIdAndMediaId(Long profileId, Long mediaId);

    List<ProfileMediaRating> findByProfileIdOrderByUpdatedAtDesc(Long profileId);

    long countByProfileId(Long profileId);
}
