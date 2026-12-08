package com.animeplatform.anime_platform.repositories;

import com.animeplatform.anime_platform.models.ImageAsset;
import com.animeplatform.anime_platform.models.enums.ImageType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.Collection;
import java.util.List;

@Repository
public interface ImageAssetRepository extends JpaRepository<ImageAsset, Long> {

    @Query("""
            select i.id as id, i.media.id as ownerId, i.imageType as imageType,
                   i.sortOrder as sortOrder, i.mimeType as mimeType,
                   i.width as width, i.height as height, i.altText as altText,
                   i.updatedAt as updatedAt
            from ImageAsset i
            where i.media.id in :ids
            order by i.sortOrder asc, i.id asc
            """)
    List<ImageMetadata> findMetadataByMediaIds(@Param("ids") Collection<Long> ids);

    @Query("""
            select i.id as id, i.season.id as ownerId, i.imageType as imageType,
                   i.sortOrder as sortOrder, i.mimeType as mimeType,
                   i.width as width, i.height as height, i.altText as altText,
                   i.updatedAt as updatedAt
            from ImageAsset i
            where i.season.id in :ids
            order by i.sortOrder asc, i.id asc
            """)
    List<ImageMetadata> findMetadataBySeasonIds(@Param("ids") Collection<Long> ids);

    @Query("""
            select i.id as id, i.episode.id as ownerId, i.imageType as imageType,
                   i.sortOrder as sortOrder, i.mimeType as mimeType,
                   i.width as width, i.height as height, i.altText as altText,
                   i.updatedAt as updatedAt
            from ImageAsset i
            where i.episode.id in :ids
            order by i.sortOrder asc, i.id asc
            """)
    List<ImageMetadata> findMetadataByEpisodeIds(@Param("ids") Collection<Long> ids);

    @Query("""
            select i.id as id, i.profile.id as ownerId, i.imageType as imageType,
                   i.sortOrder as sortOrder, i.mimeType as mimeType,
                   i.width as width, i.height as height, i.altText as altText,
                   i.updatedAt as updatedAt
            from ImageAsset i
            where i.profile.id in :ids
            order by i.sortOrder asc, i.id asc
            """)
    List<ImageMetadata> findMetadataByProfileIds(@Param("ids") Collection<Long> ids);

    interface ImageMetadata {
        Long getId();

        Long getOwnerId();

        ImageType getImageType();

        Integer getSortOrder();

        String getMimeType();

        Integer getWidth();

        Integer getHeight();

        String getAltText();

        java.time.OffsetDateTime getUpdatedAt();
    }
}
