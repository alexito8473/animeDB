package com.animeplatform.anime_platform.repositories;

import com.animeplatform.anime_platform.models.ProfileListEntry;
import com.animeplatform.anime_platform.models.ProfileListId;
import com.animeplatform.anime_platform.models.enums.ProfileListType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface ProfileListRepository extends JpaRepository<ProfileListEntry, ProfileListId> {

    @Query("""
            select entry from ProfileListEntry entry
            where entry.id.profileId = :profileId
              and entry.id.listType = :listType
            order by entry.createdAt desc
            """)
    List<ProfileListEntry> findByProfileAndType(
            @Param("profileId") Long profileId,
            @Param("listType") ProfileListType listType
    );

    @Query("""
            select entry from ProfileListEntry entry
            where entry.id.profileId = :profileId
              and entry.id.mediaId = :mediaId
              and entry.id.listType = :listType
            """)
    Optional<ProfileListEntry> findByProfileMediaAndType(
            @Param("profileId") Long profileId,
            @Param("mediaId") Long mediaId,
            @Param("listType") ProfileListType listType
    );

    @Query("""
            select count(entry) from ProfileListEntry entry
            where entry.id.profileId = :profileId
              and entry.id.listType = :listType
            """)
    long countByProfileAndType(
            @Param("profileId") Long profileId,
            @Param("listType") ProfileListType listType
    );
}
