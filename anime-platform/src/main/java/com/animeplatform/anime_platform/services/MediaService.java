package com.animeplatform.anime_platform.services;

import com.animeplatform.anime_platform.config.exceptions.BadRequestException;
import com.animeplatform.anime_platform.config.exceptions.ResourceNotFoundException;
import com.animeplatform.anime_platform.dtos.MediaDetailResponse;
import com.animeplatform.anime_platform.dtos.MediaImageSet;
import com.animeplatform.anime_platform.dtos.MediaRequest;
import com.animeplatform.anime_platform.dtos.MediaSummaryResponse;
import com.animeplatform.anime_platform.dtos.SeasonImageSet;
import com.animeplatform.anime_platform.dtos.SeasonResponse;
import com.animeplatform.anime_platform.dtos.VideoSourceResponse;
import com.animeplatform.anime_platform.models.Genre;
import com.animeplatform.anime_platform.models.Media;
import com.animeplatform.anime_platform.models.Season;
import com.animeplatform.anime_platform.models.enums.MediaCategory;
import com.animeplatform.anime_platform.models.enums.MediaFormat;
import com.animeplatform.anime_platform.models.enums.MediaStatus;
import com.animeplatform.anime_platform.repositories.EpisodeRepository;
import com.animeplatform.anime_platform.repositories.GenreRepository;
import com.animeplatform.anime_platform.repositories.MediaRepository;
import com.animeplatform.anime_platform.repositories.SeasonRepository;
import com.animeplatform.anime_platform.repositories.specifications.MediaSpecifications;
import com.animeplatform.anime_platform.services.admin.CatalogVersionService;
import lombok.RequiredArgsConstructor;
import org.springframework.cache.annotation.Cacheable;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

@Service
@RequiredArgsConstructor
public class MediaService {

    private static final Set<Integer> ALLOWED_MIN_AGES = Set.of(0, 7, 13, 16, 18);

    private final MediaRepository mediaRepository;
    private final SeasonRepository seasonRepository;
    private final EpisodeRepository episodeRepository;
    private final GenreRepository genreRepository;
    private final ImageService imageService;
    private final VideoService videoService;
    private final CatalogMapper mapper;
    private final SlugService slugService;
    private final CatalogVersionService catalogVersionService;

    // ============================================================
    // CONSULTA PÚBLICA
    // ============================================================

    @Transactional(readOnly = true)
    public Page<MediaSummaryResponse> list(
            String search,
            MediaCategory category,
            MediaFormat format,
            MediaStatus status,
            String genreSlug,
            Integer year,
            Boolean featured,
            Pageable pageable
    ) {
        Specification<Media> specification = MediaSpecifications.withFilters(
                search, category, format, status, genreSlug, year, featured
        );

        Page<Media> page = mediaRepository.findAll(specification, pageable);
        Map<Long, MediaImageSet> images = imageService.imagesForMedia(
                page.getContent().stream().map(Media::getId).toList()
        );

        return page.map(media -> mapper.toSummary(media, images.get(media.getId())));
    }

    @Transactional(readOnly = true)
    @Cacheable(cacheNames = "catalog:featured", key = "@catalogVersionService.current() + ':' + #limit")
    public List<MediaSummaryResponse> featured(int limit) {
        int size = Math.min(Math.max(limit, 1), 50);
        Pageable pageable = PageRequest.of(
                0,
                size,
                Sort.by(Sort.Order.desc("releaseYear"), Sort.Order.asc("title"))
        );

        Page<Media> page = mediaRepository.findByFeaturedTrue(pageable);
        Map<Long, MediaImageSet> images = imageService.imagesForMedia(
                page.getContent().stream().map(Media::getId).toList()
        );

        return page.getContent().stream()
                .map(media -> mapper.toSummary(media, images.get(media.getId())))
                .toList();
    }

    @Transactional(readOnly = true)
    @Cacheable(cacheNames = "catalog:media", key = "@catalogVersionService.current() + ':' + #slug")
    public MediaDetailResponse getBySlug(String slug) {
        Media media = mediaRepository.findBySlug(slug)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró el título: " + slug));

        MediaImageSet images = imageService.imagesForMedia(media.getId());

        List<Season> seasons = seasonRepository.findByMediaIdOrderBySeasonNumberAsc(media.getId());
        List<Long> seasonIds = seasons.stream().map(Season::getId).toList();

        Map<Long, SeasonImageSet> seasonImages = imageService.imagesForSeasons(seasonIds);
        Map<Long, Long> episodeCounts = episodeCounts(seasonIds);

        List<SeasonResponse> seasonResponses = seasons.stream()
                .map(season -> mapper.toSeason(
                        season,
                        seasonImages.get(season.getId()),
                        episodeCounts.getOrDefault(season.getId(), 0L),
                        List.of()
                ))
                .toList();

        long totalEpisodes = episodeCounts.values().stream().mapToLong(Long::longValue).sum();
        List<VideoSourceResponse> videos = videoService.forMedia(media.getId());

        return mapper.toDetail(media, images, seasonResponses, videos, totalEpisodes);
    }

    @Transactional(readOnly = true)
    public MediaDetailResponse getById(Long id) {
        Media media = findMedia(id);
        return getBySlug(media.getSlug());
    }

    // ============================================================
    // ADMIN
    // ============================================================

    @Transactional
    public MediaDetailResponse create(MediaRequest request) {
        Media media = new Media();
        apply(media, request);
        Media saved = mediaRepository.save(media);
        catalogVersionService.bump();
        return getBySlug(saved.getSlug());
    }

    @Transactional
    public MediaDetailResponse update(Long id, MediaRequest request) {
        Media media = findMedia(id);
        apply(media, request);
        Media saved = mediaRepository.save(media);
        catalogVersionService.bump();
        return getBySlug(saved.getSlug());
    }

    @Transactional
    public void delete(Long id) {
        Media media = findMedia(id);
        mediaRepository.delete(media);
        catalogVersionService.bump();
    }

    // ============================================================
    // INTERNOS
    // ============================================================

    private void apply(Media media, MediaRequest request) {
        media.setCategory(request.category());
        media.setFormat(request.format());
        media.setDemographic(request.demographic());
        media.setTitle(request.title().trim());
        media.setOriginalTitle(trimToNull(request.originalTitle()));
        media.setSynopsis(trimToNull(request.synopsis()));
        media.setReleaseYear(request.releaseYear());
        media.setEndYear(request.endYear());

        if (request.releaseYear() != null
                && request.endYear() != null
                && request.endYear() < request.releaseYear()) {
            throw new BadRequestException("El año de fin no puede ser anterior al año de estreno");
        }

        if (request.status() != null) {
            media.setStatus(request.status());
        } else if (media.getStatus() == null) {
            media.setStatus(MediaStatus.FINISHED);
        }

        if (request.minAge() != null) {
            if (!ALLOWED_MIN_AGES.contains(request.minAge())) {
                throw new BadRequestException("La edad mínima debe ser 0, 7, 13, 16 o 18");
            }
            media.setMinAge(request.minAge());
        } else if (media.getMinAge() == null) {
            media.setMinAge(0);
        }

        media.setDurationMinutes(request.durationMinutes());
        media.setEpisodeDurationMinutes(request.episodeDurationMinutes());
        media.setCountry(trimToNull(request.country()));
        media.setStudio(trimToNull(request.studio()));
        media.setTrailerUrl(trimToNull(request.trailerUrl()));

        if (request.featured() != null) {
            media.setFeatured(request.featured());
        }

        String slugSource = request.slug() != null && !request.slug().isBlank()
                ? request.slug()
                : request.title();
        media.setSlug(slugService.uniqueMediaSlug(slugSource, media.getId()));

        if (request.genreIds() != null) {
            Set<Genre> genres = new HashSet<>(genreRepository.findAllById(request.genreIds()));
            if (genres.size() != request.genreIds().size()) {
                throw new BadRequestException("Alguno de los géneros indicados no existe");
            }
            media.setGenres(genres);
        }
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

    private Media findMedia(Long id) {
        return mediaRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró el título " + id));
    }

    private String trimToNull(String value) {
        if (value == null) {
            return null;
        }
        String trimmed = value.trim();
        return trimmed.isEmpty() ? null : trimmed;
    }
}
