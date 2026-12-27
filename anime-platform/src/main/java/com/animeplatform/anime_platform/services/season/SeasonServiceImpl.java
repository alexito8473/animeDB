package com.animeplatform.anime_platform.services.season;

import com.animeplatform.anime_platform.config.exceptions.ConflictException;
import com.animeplatform.anime_platform.config.exceptions.ResourceNotFoundException;
import com.animeplatform.anime_platform.dtos.*;
import com.animeplatform.anime_platform.models.Episode;
import com.animeplatform.anime_platform.models.Media;
import com.animeplatform.anime_platform.models.Season;
import com.animeplatform.anime_platform.models.enums.EpisodeStatus;
import com.animeplatform.anime_platform.repositories.EpisodeRepository;
import com.animeplatform.anime_platform.repositories.MediaRepository;
import com.animeplatform.anime_platform.repositories.SeasonRepository;
import com.animeplatform.anime_platform.repositories.VideoSourceRepository;
import com.animeplatform.anime_platform.services.video.VideoService;
import com.animeplatform.anime_platform.services.admin.catalog.CatalogVersionService;
import com.animeplatform.anime_platform.services.image.ImageService;
import com.animeplatform.anime_platform.utils.mapper.CatalogMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.cache.annotation.Cacheable;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

@Service
@RequiredArgsConstructor
public class SeasonServiceImpl implements SeasonService {

    private final MediaRepository mediaRepository;
    private final SeasonRepository seasonRepository;
    private final EpisodeRepository episodeRepository;
    private final VideoSourceRepository videoSourceRepository;
    private final ImageService imageService;
    private final VideoService videoService;
    private final CatalogMapper mapper;
    private final CatalogVersionService catalogVersionService;

    // ============================================================
    // CONSULTA PÚBLICA
    // ============================================================

    @Transactional(readOnly = true)
    @Cacheable(cacheNames = "catalog:seasons", key = "@catalogVersionService.current() + ':' + #mediaSlug")
    @Override
    public List<SeasonResponse> listByMediaSlug(String mediaSlug) {
        Media media = findMediaBySlug(mediaSlug);
        List<Season> seasons = seasonRepository.findByMediaIdOrderBySeasonNumberAsc(media.getId());
        List<Long> seasonIds = seasons.stream().map(Season::getId).toList();

        Map<Long, SeasonImageSet> images = imageService.imagesForSeasons(seasonIds);
        Map<Long, Long> counts = episodeCounts(seasonIds);

        return seasons.stream()
                .map(season -> mapper.toSeason(
                        season,
                        images.get(season.getId()),
                        counts.getOrDefault(season.getId(), 0L),
                        List.of()
                ))
                .toList();
    }

    @Transactional(readOnly = true)
    @Cacheable(cacheNames = "catalog:season", key = "@catalogVersionService.current() + ':' + #mediaSlug + ':' + #seasonNumber")
    @Override
    public SeasonResponse getSeason(String mediaSlug, int seasonNumber) {
        Season season = findSeason(mediaSlug, seasonNumber);
        List<Episode> episodes =
                episodeRepository.findBySeasonIdOrderByEpisodeNumberAsc(season.getId());

        return toSeasonResponse(season, episodes, true);
    }

    @Transactional(readOnly = true)
    @Cacheable(cacheNames = "catalog:episodes", key = "@catalogVersionService.current() + ':' + #mediaSlug + ':' + #seasonNumber")
    @Override
    public List<EpisodeResponse> listEpisodes(String mediaSlug, int seasonNumber) {
        Season season = findSeason(mediaSlug, seasonNumber);
        List<Episode> episodes =
                episodeRepository.findBySeasonIdOrderByEpisodeNumberAsc(season.getId());

        return toEpisodeResponses(episodes);
    }

    @Transactional(readOnly = true)
    @Cacheable(cacheNames = "catalog:episode", key = "@catalogVersionService.current() + ':' + #mediaSlug + ':' + #seasonNumber + ':' + #episodeNumber")
    @Override
    public EpisodeResponse getEpisode(String mediaSlug, int seasonNumber, int episodeNumber) {
        Episode episode = episodeRepository
                .findBySeason_Media_SlugAndSeason_SeasonNumberAndEpisodeNumber(
                        mediaSlug, seasonNumber, episodeNumber)
                .orElseThrow(() -> new ResourceNotFoundException(
                        "No se encontró el episodio " + seasonNumber + "x" + episodeNumber));

        EpisodeImageSet images = imageService.imagesForEpisode(episode.getId());
        List<VideoSourceResponse> videos = videoService.forEpisode(episode.getId());

        return mapper.toEpisode(episode, images, videos);
    }

    @Transactional(readOnly = true)
    @Override
    public Page<EpisodeSummaryResponse> pageEpisodes(
            String mediaSlug,
            int seasonNumber,
            String search,
            Pageable pageable
    ) {
        Season season = findSeason(mediaSlug, seasonNumber);
        return pageEpisodesForSeason(season.getId(), search, pageable);
    }

    @Transactional(readOnly = true)
    @Override
    public Page<EpisodeSummaryResponse> pageEpisodesForSeason(
            Long seasonId,
            String search,
            Pageable pageable
    ) {
        Season season = findSeasonById(seasonId);
        String query = search == null || search.isBlank() ? null : search.trim();

        Page<Episode> page = episodeRepository.searchBySeason(season.getId(), query, pageable);
        List<Long> episodeIds = page.getContent().stream().map(Episode::getId).toList();

        Map<Long, EpisodeImageSet> images = imageService.imagesForEpisodes(episodeIds);
        Map<Long, Long> videoCounts = videoCounts(episodeIds);

        return page.map(episode -> mapper.toEpisodeSummary(
                episode,
                images.get(episode.getId()),
                videoCounts.getOrDefault(episode.getId(), 0L)
        ));
    }

    @Transactional(readOnly = true)
    @Override
    public EpisodeResponse getEpisodeById(Long episodeId) {
        Episode episode = findEpisodeById(episodeId);
        return mapper.toEpisode(
                episode,
                imageService.imagesForEpisode(episodeId),
                videoService.forEpisode(episodeId)
        );
    }

    @Transactional(readOnly = true)
    @Override
    public SeasonResponse getSeasonById(Long seasonId) {
        Season season = findSeasonById(seasonId);
        long count = episodeRepository.countBySeasonId(seasonId);

        return mapper.toSeason(
                season,
                imageService.imagesForSeason(seasonId),
                count,
                List.of()
        );
    }

    // ============================================================
    // ADMIN · TEMPORADAS
    // ============================================================

    @Transactional
    @Override
    public SeasonResponse createSeason(Long mediaId, SeasonRequest request) {
        Media media = findMedia(mediaId);

        if (seasonRepository.existsByMediaIdAndSeasonNumber(mediaId, request.seasonNumber())) {
            throw new ConflictException("Ya existe la temporada " + request.seasonNumber());
        }

        Season season = new Season();
        season.setMedia(media);
        apply(season, request);

        Season saved = seasonRepository.save(season);
        catalogVersionService.bump();
        return mapper.toSeason(saved, imageService.imagesForSeason(saved.getId()), 0, List.of());
    }

    @Transactional
    @Override
    public SeasonResponse updateSeason(Long seasonId, SeasonRequest request) {
        Season season = findSeasonById(seasonId);

        if (seasonRepository.existsByMediaIdAndSeasonNumberAndIdNot(
                season.getMedia().getId(), request.seasonNumber(), seasonId)) {
            throw new ConflictException("Ya existe la temporada " + request.seasonNumber());
        }

        apply(season, request);
        Season saved = seasonRepository.save(season);
        catalogVersionService.bump();

        long count = episodeRepository.countBySeasonId(saved.getId());
        return mapper.toSeason(saved, imageService.imagesForSeason(saved.getId()), count, List.of());
    }

    @Transactional
    @Override
    public void deleteSeason(Long seasonId) {
        Season season = findSeasonById(seasonId);
        seasonRepository.delete(season);
        catalogVersionService.bump();
    }

    // ============================================================
    // ADMIN · EPISODIOS
    // ============================================================

    @Transactional
    @Override
    public EpisodeResponse createEpisode(Long seasonId, EpisodeRequest request) {
        Season season = findSeasonById(seasonId);

        if (episodeRepository.existsBySeasonIdAndEpisodeNumber(seasonId, request.episodeNumber())) {
            throw new ConflictException("Ya existe el episodio " + request.episodeNumber());
        }

        Episode episode = new Episode();
        episode.setSeason(season);
        apply(episode, request);

        Episode saved = episodeRepository.save(episode);
        catalogVersionService.bump();
        return mapper.toEpisode(saved, imageService.imagesForEpisode(saved.getId()), List.of());
    }

    @Transactional
    @Override
    public EpisodeResponse updateEpisode(Long episodeId, EpisodeRequest request) {
        Episode episode = findEpisodeById(episodeId);

        if (episodeRepository.existsBySeasonIdAndEpisodeNumberAndIdNot(
                episode.getSeason().getId(), request.episodeNumber(), episodeId)) {
            throw new ConflictException("Ya existe el episodio " + request.episodeNumber());
        }

        apply(episode, request);
        Episode saved = episodeRepository.save(episode);
        catalogVersionService.bump();

        return mapper.toEpisode(
                saved,
                imageService.imagesForEpisode(saved.getId()),
                videoService.forEpisode(saved.getId())
        );
    }

    @Transactional
    @Override
    public void deleteEpisode(Long episodeId) {
        Episode episode = findEpisodeById(episodeId);
        episodeRepository.delete(episode);
        catalogVersionService.bump();
    }

    // ============================================================
    // INTERNOS
    // ============================================================

    private SeasonResponse toSeasonResponse(Season season, List<Episode> episodes, boolean includeEpisodes) {
        SeasonImageSet images = imageService.imagesForSeason(season.getId());
        List<EpisodeResponse> episodeResponses = includeEpisodes
                ? toEpisodeResponses(episodes)
                : List.of();

        return mapper.toSeason(season, images, episodes.size(), episodeResponses);
    }

    private List<EpisodeResponse> toEpisodeResponses(List<Episode> episodes) {
        if (episodes.isEmpty()) {
            return List.of();
        }

        List<Long> episodeIds = episodes.stream().map(Episode::getId).toList();
        Map<Long, EpisodeImageSet> images = imageService.imagesForEpisodes(episodeIds);
        Map<Long, List<VideoSourceResponse>> videos = new HashMap<>(videoService.forEpisodes(episodeIds));

        return episodes.stream()
                .map(episode -> mapper.toEpisode(
                        episode,
                        images.get(episode.getId()),
                        videos.getOrDefault(episode.getId(), List.of())
                ))
                .toList();
    }

    private Map<Long, Long> episodeCounts(List<Long> seasonIds) {
        if (seasonIds.isEmpty()) {
            return Map.of();
        }

        Map<Long, Long> result = new HashMap<>();
        for (EpisodeRepository.SeasonEpisodeCount row : episodeRepository.countBySeasonIds(seasonIds)) {
            result.put(row.getSeasonId(), row.getTotal());
        }
        return result;
    }

    private Map<Long, Long> videoCounts(List<Long> episodeIds) {
        if (episodeIds.isEmpty()) {
            return Map.of();
        }

        Map<Long, Long> result = new HashMap<>();
        for (VideoSourceRepository.EpisodeVideoCount row : videoSourceRepository.countByEpisodeIds(episodeIds)) {
            result.put(row.getEpisodeId(), row.getTotal());
        }
        return result;
    }

    private void apply(Season season, SeasonRequest request) {
        season.setSeasonNumber(request.seasonNumber());
        season.setTitle(trimToNull(request.title()));
        season.setSynopsis(trimToNull(request.synopsis()));
        season.setReleaseYear(request.releaseYear());
    }

    private void apply(Episode episode, EpisodeRequest request) {
        episode.setEpisodeNumber(request.episodeNumber());
        episode.setTitle(request.title().trim());
        episode.setSynopsis(trimToNull(request.synopsis()));
        episode.setDurationSeconds(request.durationSeconds());
        episode.setAirDate(request.airDate());

        if (request.status() != null) {
            episode.setStatus(request.status());
        } else if (episode.getStatus() == null) {
            episode.setStatus(EpisodeStatus.ACTIVE);
        }
    }

    private Media findMediaBySlug(String slug) {
        return mediaRepository.findBySlug(slug)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró el título: " + slug));
    }

    private Media findMedia(Long id) {
        return mediaRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró el título " + id));
    }

    private Season findSeason(String mediaSlug, int seasonNumber) {
        return seasonRepository.findByMedia_SlugAndSeasonNumber(mediaSlug, seasonNumber)
                .orElseThrow(() -> new ResourceNotFoundException(
                        "No se encontró la temporada " + seasonNumber + " de " + mediaSlug));
    }

    private Season findSeasonById(Long id) {
        return seasonRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró la temporada " + id));
    }

    private Episode findEpisodeById(Long id) {
        return episodeRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró el episodio " + id));
    }

    private String trimToNull(String value) {
        if (value == null) {
            return null;
        }
        String trimmed = value.trim();
        return trimmed.isEmpty() ? null : trimmed;
    }
}

