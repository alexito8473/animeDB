package com.animeplatform.anime_platform.services.media;

import com.animeplatform.anime_platform.dtos.MediaDetailResponse;
import com.animeplatform.anime_platform.dtos.MediaRequest;
import com.animeplatform.anime_platform.dtos.MediaSummaryResponse;
import com.animeplatform.anime_platform.models.enums.MediaCategory;
import com.animeplatform.anime_platform.models.enums.MediaFormat;
import com.animeplatform.anime_platform.models.enums.MediaStatus;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import java.util.List;
import java.util.Set;

public interface MediaService {

   Set<Integer> ALLOWED_MIN_AGES = Set.of(0, 7, 13, 16, 18);

   Page<MediaSummaryResponse> list(
            String search,
            MediaCategory category,
            MediaFormat format,
            MediaStatus status,
            String genreSlug,
            Integer year,
            Boolean featured,
            Pageable pageable
    );
    List<MediaSummaryResponse> featured(int limit);

    MediaDetailResponse getBySlug(String slug);

    MediaDetailResponse getById(Long id);

    MediaDetailResponse create(MediaRequest request);

     MediaDetailResponse update(Long id, MediaRequest request);

    void delete(Long id);
}
