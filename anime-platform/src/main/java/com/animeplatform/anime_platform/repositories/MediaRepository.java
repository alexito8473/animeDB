package com.animeplatform.anime_platform.repositories;

import com.animeplatform.anime_platform.models.Media;
import com.animeplatform.anime_platform.models.enums.MediaCategory;
import com.animeplatform.anime_platform.models.enums.MediaFormat;
import com.animeplatform.anime_platform.models.enums.MediaStatus;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

@Repository
public interface MediaRepository extends JpaRepository<Media, Long>, JpaSpecificationExecutor<Media> {

    Optional<Media> findBySlug(String slug);

    @EntityGraph(attributePaths = "genres")
    @Query("select media from Media media where media.slug = :slug")
    Optional<Media> findBySlugWithGenres(@Param("slug") String slug);

    boolean existsBySlug(String slug);

    boolean existsBySlugAndIdNot(String slug, Long id);

    Page<Media> findByFeaturedTrue(Pageable pageable);

    @Query("select distinct media from Media media left join fetch media.genres")
    List<Media> findAllWithGenres();

    long countByCategory(MediaCategory category);

    long countByFormat(MediaFormat format);

    long countByFormatAndCategoryNot(MediaFormat format, MediaCategory category);

    long countByFormatIn(Collection<MediaFormat> formats);

    @Query("""
            select media from Media media
            where media.status = :status
            order by case when media.releaseYear is null then 1 else 0 end,
                     media.releaseYear asc,
                     media.title asc
            """)
    List<Media> findUpcoming(@Param("status") MediaStatus status, Pageable pageable);
}
