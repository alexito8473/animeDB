package com.animeplatform.anime_platform.repositories;

import com.animeplatform.anime_platform.models.Episode;
import com.animeplatform.anime_platform.models.enums.EpisodeStatus;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDate;
import java.util.Collection;
import java.util.List;
import java.util.Optional;

@Repository
public interface EpisodeRepository extends JpaRepository<Episode, Long> {

    List<Episode> findBySeasonIdOrderByEpisodeNumberAsc(Long seasonId);

    @Query("""
            select episode from Episode episode
            where episode.season.media.id = :mediaId
            order by episode.season.seasonNumber asc, episode.episodeNumber asc
            """)
    List<Episode> findByMediaIdOrderBySeasonAndEpisode(@Param("mediaId") Long mediaId);



    // se ha borrado             and (
    //                :q is null
    //                or lower(e.title) like lower(concat('%', :q, '%'))
    //                or cast(e.episodeNumber as string) like concat('%', :q, '%')
    //              ) para acer pruebas

    @Query("""
            select e from Episode e
            where e.season.id = :seasonId
  
            """)
    Page<Episode> searchBySeason(
            @Param("seasonId") Long seasonId,
            @Param("q") String q,
            Pageable pageable
    );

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

    @EntityGraph(attributePaths = {"season", "season.media"})
    @Query("""
            select episode from Episode episode
            where episode.status = :status
              and exists (
                  select video.id from VideoSource video where video.episode = episode
              )
            order by episode.createdAt desc, episode.id desc
            """)
    List<Episode> findLatestPlayable(
            @Param("status") EpisodeStatus status,
            Pageable pageable
    );

    @EntityGraph(attributePaths = {"season", "season.media"})
    @Query("""
            select episode from Episode episode
            where episode.status = :status
              and episode.airDate is not null
              and episode.airDate >= :today
            order by episode.airDate asc, episode.id asc
            """)
    List<Episode> findUpcoming(
            @Param("status") EpisodeStatus status,
            @Param("today") LocalDate today,
            Pageable pageable
    );

    interface SeasonEpisodeCount {
        Long getSeasonId();

        Long getTotal();
    }
}
