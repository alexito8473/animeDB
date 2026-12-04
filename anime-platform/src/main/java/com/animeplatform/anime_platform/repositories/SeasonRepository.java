package com.animeplatform.anime_platform.repositories;

import com.animeplatform.anime_platform.models.Season;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface SeasonRepository extends JpaRepository<Season, Long> {

    List<Season> findByMediaIdOrderBySeasonNumberAsc(Long mediaId);

    Optional<Season> findByMediaIdAndSeasonNumber(Long mediaId, Integer seasonNumber);

    Optional<Season> findByMedia_SlugAndSeasonNumber(String mediaSlug, Integer seasonNumber);

    boolean existsByMediaIdAndSeasonNumber(Long mediaId, Integer seasonNumber);

    boolean existsByMediaIdAndSeasonNumberAndIdNot(Long mediaId, Integer seasonNumber, Long id);

    long countByMediaId(Long mediaId);
}
