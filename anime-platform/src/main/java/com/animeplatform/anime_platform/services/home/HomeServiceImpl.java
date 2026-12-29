package com.animeplatform.anime_platform.services.home;

import com.animeplatform.anime_platform.dtos.CatalogStatsResponse;
import com.animeplatform.anime_platform.dtos.EpisodeImageSet;
import com.animeplatform.anime_platform.dtos.HomeResponse;
import com.animeplatform.anime_platform.dtos.ImageResponse;
import com.animeplatform.anime_platform.dtos.LatestEpisodeResponse;
import com.animeplatform.anime_platform.dtos.LatestSeasonResponse;
import com.animeplatform.anime_platform.dtos.MediaImageSet;
import com.animeplatform.anime_platform.dtos.MediaSummaryResponse;
import com.animeplatform.anime_platform.dtos.SeasonImageSet;
import com.animeplatform.anime_platform.dtos.UpcomingReleaseResponse;
import com.animeplatform.anime_platform.models.Episode;
import com.animeplatform.anime_platform.models.Media;
import com.animeplatform.anime_platform.models.Season;
import com.animeplatform.anime_platform.models.enums.EpisodeStatus;
import com.animeplatform.anime_platform.models.enums.MediaCategory;
import com.animeplatform.anime_platform.models.enums.MediaFormat;
import com.animeplatform.anime_platform.models.enums.MediaStatus;
import com.animeplatform.anime_platform.models.enums.UpcomingReleaseType;
import com.animeplatform.anime_platform.repositories.EpisodeRepository;
import com.animeplatform.anime_platform.repositories.MediaRepository;
import com.animeplatform.anime_platform.repositories.SeasonRepository;
import com.animeplatform.anime_platform.repositories.VideoSourceRepository;
import com.animeplatform.anime_platform.services.image.ImageService;
import com.animeplatform.anime_platform.utils.mapper.CatalogMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.cache.annotation.Cacheable;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

@Service
@RequiredArgsConstructor
public class HomeServiceImpl implements HomeService {

    private static final int MAX_LIMIT = 30;
    private static final List<MediaFormat> OTHER_FORMATS = List.of(
            MediaFormat.OVA,
            MediaFormat.ONA,
            MediaFormat.SPECIAL,
            MediaFormat.SHORT
    );

    private final MediaRepository mediaRepository;
    private final SeasonRepository seasonRepository;
    private final EpisodeRepository episodeRepository;
    private final VideoSourceRepository videoSourceRepository;
    private final ImageService imageService;
    private final CatalogMapper mapper;

    @Transactional(readOnly = true)
    @Cacheable(cacheNames = "catalog:home", key = "@catalogVersionService.current() + ':' + #limit")
    @Override
    public HomeResponse home(int limit) {
        int size = Math.min(Math.max(limit, 1), MAX_LIMIT);

        return new HomeResponse(
                recentMedia(size),
                latestSeasons(size),
                latestEpisodes(size),
                upcomingReleases(size),
                stats()
        );
    }

    private List<MediaSummaryResponse> recentMedia(int size) {
        Pageable pageable = PageRequest.of(
                0,
                size,
                Sort.by(Sort.Order.desc("createdAt"), Sort.Order.desc("id"))
        );
        List<Media> media = mediaRepository.findAll(pageable).getContent();
        if (media.isEmpty()) {
            return List.of();
        }

        Map<Long, MediaImageSet> images = imageService.imagesForMedia(
                media.stream().map(Media::getId).toList()
        );
        return media.stream()
                .map(item -> mapper.toSummary(item, images.get(item.getId())))
                .toList();
    }

    private List<LatestSeasonResponse> latestSeasons(int size) {
        List<Season> seasons = seasonRepository.findLatestWithEpisodes(PageRequest.of(0, size));
        if (seasons.isEmpty()) {
            return List.of();
        }

        List<Long> seasonIds = seasons.stream().map(Season::getId).toList();
        List<Long> mediaIds = seasons.stream()
                .map(season -> season.getMedia().getId())
                .distinct()
                .toList();
        Map<Long, SeasonImageSet> seasonImages = imageService.imagesForSeasons(seasonIds);
        Map<Long, MediaImageSet> mediaImages = imageService.imagesForMedia(mediaIds);
        Map<Long, Long> episodeCounts = seasonEpisodeCounts(seasonIds);

        return seasons.stream()
                .map(season -> {
                    Media media = season.getMedia();
                    SeasonImageSet images = seasonImages.get(season.getId());
                    MediaImageSet fallback = mediaImages.get(media.getId());

                    return new LatestSeasonResponse(
                            media.getId(),
                            media.getSlug(),
                            media.getTitle(),
                            season.getSeasonNumber(),
                            season.getTitle(),
                            firstUrl(
                                    images == null ? null : images.poster(),
                                    fallback == null ? null : fallback.poster()
                            ),
                            firstUrl(
                                    images == null ? null : images.backdrop(),
                                    fallback == null ? null : fallback.backdrop()
                            ),
                            season.getReleaseYear() != null
                                    ? season.getReleaseYear()
                                    : media.getReleaseYear(),
                            episodeCounts.getOrDefault(season.getId(), 0L)
                    );
                })
                .toList();
    }

    private List<LatestEpisodeResponse> latestEpisodes(int size) {
        List<Episode> episodes = episodeRepository.findLatestPlayable(
                EpisodeStatus.ACTIVE,
                PageRequest.of(0, size)
        );
        if (episodes.isEmpty()) {
            return List.of();
        }

        List<Long> episodeIds = episodes.stream().map(Episode::getId).toList();
        List<Long> mediaIds = episodes.stream()
                .map(episode -> episode.getSeason().getMedia().getId())
                .distinct()
                .toList();
        Map<Long, EpisodeImageSet> episodeImages = imageService.imagesForEpisodes(episodeIds);
        Map<Long, MediaImageSet> mediaImages = imageService.imagesForMedia(mediaIds);
        Map<Long, Long> videoCounts = episodeVideoCounts(episodeIds);

        return episodes.stream()
                .map(episode -> {
                    Season season = episode.getSeason();
                    Media media = season.getMedia();
                    EpisodeImageSet episodeImage = episodeImages.get(episode.getId());
                    MediaImageSet mediaImage = mediaImages.get(media.getId());

                    return new LatestEpisodeResponse(
                            media.getId(),
                            media.getSlug(),
                            media.getTitle(),
                            season.getSeasonNumber(),
                            episode.getEpisodeNumber(),
                            episode.getTitle(),
                            imageUrl(episodeImage == null ? null : episodeImage.thumbnail()),
                            imageUrl(mediaImage == null ? null : mediaImage.backdrop()),
                            imageUrl(mediaImage == null ? null : mediaImage.poster()),
                            episode.getDurationSeconds(),
                            episode.getAirDate(),
                            videoCounts.getOrDefault(episode.getId(), 0L)
                    );
                })
                .toList();
    }

    private List<UpcomingReleaseResponse> upcomingReleases(int size) {
        List<UpcomingReleaseResponse> upcoming = new ArrayList<>();

        List<Episode> episodes = episodeRepository.findUpcoming(
                EpisodeStatus.UPCOMING,
                LocalDate.now(),
                PageRequest.of(0, size)
        );
        if (!episodes.isEmpty()) {
            List<Long> episodeIds = episodes.stream().map(Episode::getId).toList();
            List<Long> mediaIds = episodes.stream()
                    .map(episode -> episode.getSeason().getMedia().getId())
                    .distinct()
                    .toList();
            Map<Long, EpisodeImageSet> episodeImages = imageService.imagesForEpisodes(episodeIds);
            Map<Long, MediaImageSet> mediaImages = imageService.imagesForMedia(mediaIds);

            for (Episode episode : episodes) {
                Season season = episode.getSeason();
                Media media = season.getMedia();
                EpisodeImageSet episodeImage = episodeImages.get(episode.getId());
                MediaImageSet mediaImage = mediaImages.get(media.getId());

                upcoming.add(new UpcomingReleaseResponse(
                        UpcomingReleaseType.EPISODE,
                        media.getId(),
                        media.getSlug(),
                        media.getTitle(),
                        season.getSeasonNumber(),
                        episode.getEpisodeNumber(),
                        episode.getTitle(),
                        firstUrl(
                                episodeImage == null ? null : episodeImage.thumbnail(),
                                mediaImage == null ? null : mediaImage.backdrop()
                        ),
                        imageUrl(mediaImage == null ? null : mediaImage.backdrop()),
                        episode.getAirDate(),
                        media.getReleaseYear()
                ));
            }
        }

        int remaining = size - upcoming.size();
        if (remaining > 0) {
            List<Media> media = mediaRepository.findUpcoming(
                    MediaStatus.UPCOMING,
                    PageRequest.of(0, remaining)
            );
            if (!media.isEmpty()) {
                Map<Long, MediaImageSet> images = imageService.imagesForMedia(
                        media.stream().map(Media::getId).toList()
                );
                for (Media item : media) {
                    MediaImageSet image = images.get(item.getId());
                    upcoming.add(new UpcomingReleaseResponse(
                            UpcomingReleaseType.MEDIA,
                            item.getId(),
                            item.getSlug(),
                            item.getTitle(),
                            null,
                            null,
                            item.getTitle(),
                            imageUrl(image == null ? null : image.poster()),
                            imageUrl(image == null ? null : image.backdrop()),
                            null,
                            item.getReleaseYear()
                    ));
                }
            }
        }

        return upcoming;
    }

    private CatalogStatsResponse stats() {
        return new CatalogStatsResponse(
                mediaRepository.count(),
                mediaRepository.countByCategory(MediaCategory.ANIME),
                mediaRepository.countByFormatAndCategoryNot(MediaFormat.SERIES, MediaCategory.ANIME),
                mediaRepository.countByFormat(MediaFormat.MOVIE),
                mediaRepository.countByFormatIn(OTHER_FORMATS)
        );
    }

    private Map<Long, Long> seasonEpisodeCounts(List<Long> seasonIds) {
        Map<Long, Long> result = new HashMap<>();
        for (EpisodeRepository.SeasonEpisodeCount row : episodeRepository.countBySeasonIds(seasonIds)) {
            result.put(row.getSeasonId(), row.getTotal());
        }
        return result;
    }

    private Map<Long, Long> episodeVideoCounts(List<Long> episodeIds) {
        Map<Long, Long> result = new HashMap<>();
        for (VideoSourceRepository.EpisodeVideoCount row : videoSourceRepository.countByEpisodeIds(episodeIds)) {
            result.put(row.getEpisodeId(), row.getTotal());
        }
        return result;
    }

    private String firstUrl(ImageResponse preferred, ImageResponse fallback) {
        String url = imageUrl(preferred);
        return url != null ? url : imageUrl(fallback);
    }

    private String imageUrl(ImageResponse image) {
        return image == null ? null : image.url();
    }
}
