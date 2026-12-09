package com.animeplatform.anime_platform.repositories;

import com.animeplatform.anime_platform.models.ProfileWatchProgress;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface ProfileWatchProgressRepository extends JpaRepository<ProfileWatchProgress, Long> {

    Optional<ProfileWatchProgress> findByProfileIdAndMediaId(Long profileId, Long mediaId);

    Optional<ProfileWatchProgress> findByProfileIdAndEpisodeId(Long profileId, Long episodeId);

    @Query("""
            select progress from ProfileWatchProgress progress
            where progress.profile.id = :profileId
              and progress.episode.season.id = :seasonId
            """)
    List<ProfileWatchProgress> findByProfileAndSeason(
            @Param("profileId") Long profileId,
            @Param("seasonId") Long seasonId
    );

    @Query("""
            select progress from ProfileWatchProgress progress
            where progress.profile.id = :profileId
              and progress.episode.season.media.id = :mediaId
            """)
    List<ProfileWatchProgress> findByProfileAndEpisodesOfMedia(
            @Param("profileId") Long profileId,
            @Param("mediaId") Long mediaId
    );

    List<ProfileWatchProgress> findByProfileIdAndCompletedFalseAndPositionSecondsGreaterThanOrderByUpdatedAtDesc(
            Long profileId,
            int positionSeconds,
            Pageable pageable
    );

    List<ProfileWatchProgress> findByProfileIdOrderByUpdatedAtDesc(Long profileId, Pageable pageable);

    long countByProfileIdAndCompletedTrue(Long profileId);

    long countByProfileIdAndCompletedFalseAndPositionSecondsGreaterThan(Long profileId, int positionSeconds);

    @Query("""
            select count(progress) from ProfileWatchProgress progress
            where progress.profile.id = :profileId
              and progress.completed = true
              and progress.episode is not null
            """)
    long countCompletedEpisodes(@Param("profileId") Long profileId);
}
