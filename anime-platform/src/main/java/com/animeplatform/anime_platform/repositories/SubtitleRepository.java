package com.animeplatform.anime_platform.repositories;

import com.animeplatform.anime_platform.models.Subtitle;
import com.animeplatform.anime_platform.models.enums.SubtitleFormat;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.Collection;
import java.util.List;

@Repository
public interface SubtitleRepository extends JpaRepository<Subtitle, Long> {

    List<Subtitle> findByVideoSourceIdInOrderByLanguageCodeAsc(Collection<Long> videoSourceIds);

    List<Subtitle> findByVideoSourceIdOrderByLanguageCodeAsc(Long videoSourceId);

    boolean existsByVideoSourceIdAndLanguageCodeAndFormat(
            Long videoSourceId, String languageCode, SubtitleFormat format);

    boolean existsByVideoSourceIdAndLanguageCodeAndFormatAndIdNot(
            Long videoSourceId, String languageCode, SubtitleFormat format, Long id);

    @Modifying
    @Query("""
            update Subtitle s set s.defaultSubtitle = false
            where s.videoSource.id = :videoSourceId and s.defaultSubtitle = true
            """)
    void clearDefaultForVideoSource(@Param("videoSourceId") Long videoSourceId);
}
