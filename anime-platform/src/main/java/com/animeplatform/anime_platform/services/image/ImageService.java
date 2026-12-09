package com.animeplatform.anime_platform.services.image;

import com.animeplatform.anime_platform.dtos.EpisodeImageSet;
import com.animeplatform.anime_platform.dtos.ImageBase64Request;
import com.animeplatform.anime_platform.dtos.ImageResponse;
import com.animeplatform.anime_platform.dtos.MediaImageSet;
import com.animeplatform.anime_platform.dtos.ProfileImageSet;
import com.animeplatform.anime_platform.dtos.SeasonImageSet;
import com.animeplatform.anime_platform.models.enums.ImageOwnerType;
import com.animeplatform.anime_platform.models.enums.ImageType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.multipart.MultipartFile;
import java.util.Collection;
import java.util.List;
import java.util.Map;

public interface ImageService {


    MediaImageSet imagesForMedia(Long mediaId);

    Map<Long, MediaImageSet> imagesForMedia(Collection<Long> mediaIds);

    SeasonImageSet imagesForSeason(Long seasonId);

    Map<Long, SeasonImageSet> imagesForSeasons(Collection<Long> seasonIds);

    EpisodeImageSet imagesForEpisode(Long episodeId);

    Map<Long, EpisodeImageSet> imagesForEpisodes(Collection<Long> episodeIds);
    ProfileImageSet imagesForProfile(Long profileId);

    List<ImageResponse> list(ImageOwnerType ownerType, Long ownerId);

    ResponseEntity<byte[]> serve(Long imageId);

    ResponseEntity<byte[]> serve(Long imageId, String ifNoneMatch);

    ImageResponse upload(
            ImageOwnerType ownerType,
            Long ownerId,
            ImageType imageType,
            Integer sortOrder,
            String altText,
            MultipartFile file
    );

    ImageResponse uploadBase64(ImageBase64Request request);

    ImageResponse replace(Long imageId, MultipartFile file);

    void delete(Long imageId);
}
