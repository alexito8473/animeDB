package com.animeplatform.anime_platform.repositories;

import com.animeplatform.anime_platform.models.Episode;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

@Repository
public interface EpisodeRepository extends JpaRepository<Episode, Long> {

    List<Episode> findBySeasonIdOrderByEpisodeNumberAsc(Long seasonId);

    Optional<Episode> findBySeasonIdAndEpisodeNumber(Long seasonId, Integer episodeNumber);

    Optional<Episode> findBySeason_Media_SlugAndSeason_SeasonNumberAndEpisodeNumber(
            String mediaSlug, Integer seasonNumber, Integer episodeNumber);

    boolean existsBySeasonIdAndEpisodeNumber(Long seasonId, Integer episodeNumber);

    boolean existsBySeasonIdAndEpisodeNumberAndIdNot(Long seasonId, Integer episodeNumber, Long id);

    long countBySeasonId(Long seasonId);

    @Query("""
            select e.season.id as seasonId, count(e) as total
            from Episode e
            where e.season.id in :seasonIds
            group by e.season.id
            """)
    List<SeasonEpisodeCount> countBySeasonIds(@Param("seasonIds") Collection<Long> seasonIds);

    interface SeasonEpisodeCount {
        Long getSeasonId();

        Long getTotal();
    }
}
