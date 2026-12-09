package com.animeplatform.anime_platform.services.video;

import com.animeplatform.anime_platform.dtos.SubtitleRequest;
import com.animeplatform.anime_platform.dtos.SubtitleResponse;
import com.animeplatform.anime_platform.dtos.VideoSourceRequest;
import com.animeplatform.anime_platform.dtos.VideoSourceResponse;
import org.springframework.web.multipart.MultipartFile;

import java.util.Collection;
import java.util.List;
import java.util.Map;

public interface VideoService {

    List<VideoSourceResponse> forMedia(Long mediaId);

    List<VideoSourceResponse> forEpisode(Long episodeId);

    Map<Long, List<VideoSourceResponse>> forEpisodes(Collection<Long> episodeIds);

    VideoSourceResponse createForMedia(Long mediaId, VideoSourceRequest request);

    VideoSourceResponse createForEpisode(Long episodeId, VideoSourceRequest request);

    VideoSourceResponse uploadForMedia(
            Long mediaId,
            MultipartFile file,
            String label,
            String quality,
            String audioLanguage,
            Boolean primary,
            boolean overwrite
    );

    VideoSourceResponse uploadForEpisode(
            Long episodeId,
            MultipartFile file,
            String label,
            String quality,
            String audioLanguage,
            Boolean primary,
            boolean overwrite
    );

    VideoSourceResponse update(Long videoSourceId, VideoSourceRequest request);

    void delete(Long videoSourceId);
    SubtitleResponse uploadSubtitle(
            Long videoSourceId,
            MultipartFile file,
            String languageCode,
            String label,
            Boolean defaultSubtitle
    );

    SubtitleResponse addSubtitle(Long videoSourceId, SubtitleRequest request);

    SubtitleResponse updateSubtitle(Long subtitleId, SubtitleRequest request);
    void deleteSubtitle(Long subtitleId);
}
