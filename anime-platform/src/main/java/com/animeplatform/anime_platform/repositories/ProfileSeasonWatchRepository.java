package com.animeplatform.anime_platform.repositories;

import com.animeplatform.anime_platform.models.ProfileSeasonWatch;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface ProfileSeasonWatchRepository extends JpaRepository<ProfileSeasonWatch, Long> {

    Optional<ProfileSeasonWatch> findByProfileIdAndSeasonId(Long profileId, Long seasonId);

    @Query("""
            select watch from ProfileSeasonWatch watch
            where watch.profile.id = :profileId
              and watch.season.media.id = :mediaId
            """)
    List<ProfileSeasonWatch> findByProfileAndMedia(
            @Param("profileId") Long profileId,
            @Param("mediaId") Long mediaId
    );

    void deleteByProfileIdAndSeasonId(Long profileId, Long seasonId);
}
