package com.animeplatform.anime_platform.repositories;

import com.animeplatform.anime_platform.models.VideoSource;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.Collection;
import java.util.List;

@Repository
public interface VideoSourceRepository extends JpaRepository<VideoSource, Long> {

    List<VideoSource> findByMediaIdOrderByPrimarySourceDescIdAsc(Long mediaId);

    List<VideoSource> findByEpisodeIdOrderByPrimarySourceDescIdAsc(Long episodeId);

    @Query("""
            select v from VideoSource v
            where v.episode.id in :episodeIds
            order by v.episode.id asc, v.primarySource desc, v.id asc
            """)
    List<VideoSource> findByEpisodeIds(@Param("episodeIds") Collection<Long> episodeIds);

    @Query("""
            select v.episode.id as episodeId, count(v) as total
            from VideoSource v
            where v.episode.id in :episodeIds
            group by v.episode.id
            """)
    List<EpisodeVideoCount> countByEpisodeIds(@Param("episodeIds") Collection<Long> episodeIds);

    @Modifying
    @Query("""
            update VideoSource v set v.primarySource = false
            where v.media.id = :mediaId and v.primarySource = true
            """)
    void clearPrimaryForMedia(@Param("mediaId") Long mediaId);

    @Modifying
    @Query("""
            update VideoSource v set v.primarySource = false
            where v.episode.id = :episodeId and v.primarySource = true
            """)
    void clearPrimaryForEpisode(@Param("episodeId") Long episodeId);

    interface EpisodeVideoCount {
        Long getEpisodeId();

        Long getTotal();
    }
}
