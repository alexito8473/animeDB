package com.animeplatform.anime_platform.repositories;

import com.animeplatform.anime_platform.models.ProfileEpisodeRating;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface ProfileEpisodeRatingRepository extends JpaRepository<ProfileEpisodeRating, Long> {

    Optional<ProfileEpisodeRating> findByProfileIdAndEpisodeId(Long profileId, Long episodeId);

    @Query("""
            select rating from ProfileEpisodeRating rating
            where rating.profile.id = :profileId
              and rating.episode.season.media.id = :mediaId
            """)
    List<ProfileEpisodeRating> findByProfileAndEpisodesOfMedia(
            @Param("profileId") Long profileId,
            @Param("mediaId") Long mediaId
    );

    List<ProfileEpisodeRating> findByProfileIdOrderByUpdatedAtDesc(Long profileId);
}
