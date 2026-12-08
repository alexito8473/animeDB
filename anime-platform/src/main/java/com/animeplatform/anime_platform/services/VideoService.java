package com.animeplatform.anime_platform.services;

import com.animeplatform.anime_platform.config.PublicUrlBuilder;
import com.animeplatform.anime_platform.config.exceptions.BadRequestException;
import com.animeplatform.anime_platform.config.exceptions.ConflictException;
import com.animeplatform.anime_platform.config.exceptions.ResourceNotFoundException;
import com.animeplatform.anime_platform.dtos.StorageUploadResponse;
import com.animeplatform.anime_platform.dtos.SubtitleRequest;
import com.animeplatform.anime_platform.dtos.SubtitleResponse;
import com.animeplatform.anime_platform.dtos.VideoSourceRequest;
import com.animeplatform.anime_platform.dtos.VideoSourceResponse;
import com.animeplatform.anime_platform.models.Episode;
import com.animeplatform.anime_platform.models.Media;
import com.animeplatform.anime_platform.models.Subtitle;
import com.animeplatform.anime_platform.models.VideoSource;
import com.animeplatform.anime_platform.models.enums.SourceType;
import com.animeplatform.anime_platform.models.enums.SubtitleFormat;
import com.animeplatform.anime_platform.repositories.EpisodeRepository;
import com.animeplatform.anime_platform.repositories.MediaRepository;
import com.animeplatform.anime_platform.repositories.SubtitleRepository;
import com.animeplatform.anime_platform.repositories.VideoSourceRepository;
import com.animeplatform.anime_platform.services.admin.CatalogVersionService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

import java.net.URI;
import java.util.ArrayList;
import java.util.Collection;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

@Service
@RequiredArgsConstructor
public class VideoService {

    private final VideoSourceRepository videoSourceRepository;
    private final SubtitleRepository subtitleRepository;
    private final MediaRepository mediaRepository;
    private final EpisodeRepository episodeRepository;
    private final StorageService storageService;
    private final PublicUrlBuilder urlBuilder;
    private final CatalogVersionService catalogVersionService;

    // ============================================================
    // CONSULTA PÚBLICA
    // ============================================================

    @Transactional(readOnly = true)
    public List<VideoSourceResponse> forMedia(Long mediaId) {
        List<VideoSource> sources =
                videoSourceRepository.findByMediaIdOrderByPrimarySourceDescIdAsc(mediaId);
        Map<Long, List<Subtitle>> subtitles = subtitlesBySource(sources);

        return sources.stream()
                .map(source -> toResponse(source, subtitles.getOrDefault(source.getId(), List.of())))
                .toList();
    }

    @Transactional(readOnly = true)
    public List<VideoSourceResponse> forEpisode(Long episodeId) {
        List<VideoSource> sources =
                videoSourceRepository.findByEpisodeIdOrderByPrimarySourceDescIdAsc(episodeId);
        Map<Long, List<Subtitle>> subtitles = subtitlesBySource(sources);

        return sources.stream()
                .map(source -> toResponse(source, subtitles.getOrDefault(source.getId(), List.of())))
                .toList();
    }

    @Transactional(readOnly = true)
    public Map<Long, List<VideoSourceResponse>> forEpisodes(Collection<Long> episodeIds) {
        if (episodeIds == null || episodeIds.isEmpty()) {
            return Map.of();
        }

        List<VideoSource> sources = videoSourceRepository.findByEpisodeIds(episodeIds);
        Map<Long, List<Subtitle>> subtitles = subtitlesBySource(sources);

        Map<Long, List<VideoSourceResponse>> result = new LinkedHashMap<>();
        for (Long episodeId : episodeIds) {
            result.put(episodeId, new ArrayList<>());
        }

        for (VideoSource source : sources) {
            Long episodeId = source.getEpisode().getId();
            result.computeIfAbsent(episodeId, key -> new ArrayList<>())
                    .add(toResponse(source, subtitles.getOrDefault(source.getId(), List.of())));
        }

        return result;
    }

    // ============================================================
    // ADMIN · VÍDEOS
    // ============================================================

    @Transactional
    public VideoSourceResponse createForMedia(Long mediaId, VideoSourceRequest request) {
        Media media = mediaRepository.findById(mediaId)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró el título " + mediaId));

        boolean firstSource = videoSourceRepository
                .findByMediaIdOrderByPrimarySourceDescIdAsc(mediaId)
                .isEmpty();

        VideoSource source = new VideoSource();
        source.setMedia(media);
        apply(source, request, firstSource, false);

        VideoSource saved = videoSourceRepository.save(source);
        catalogVersionService.bump();
        return toResponse(saved, List.of());
    }

    @Transactional
    public VideoSourceResponse createForEpisode(Long episodeId, VideoSourceRequest request) {
        Episode episode = episodeRepository.findById(episodeId)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró el episodio " + episodeId));

        boolean firstSource = videoSourceRepository
                .findByEpisodeIdOrderByPrimarySourceDescIdAsc(episodeId)
                .isEmpty();

        VideoSource source = new VideoSource();
        source.setEpisode(episode);
        apply(source, request, firstSource, false);

        VideoSource saved = videoSourceRepository.save(source);
        catalogVersionService.bump();
        return toResponse(saved, List.of());
    }

    @Transactional
    public VideoSourceResponse uploadForMedia(
            Long mediaId,
            MultipartFile file,
            String label,
            String quality,
            String audioLanguage,
            Boolean primary,
            boolean overwrite
    ) {
        Media media = findMedia(mediaId);
        StorageUploadResponse stored = storageService.storeVideoForMedia(media, file, overwrite);

        VideoSourceRequest request = new VideoSourceRequest(
                label,
                SourceType.LOCAL,
                stored.path(),
                stored.mimeType(),
                quality,
                audioLanguage,
                primary,
                stored.size(),
                null
        );

        return createForMedia(mediaId, request);
    }

    @Transactional
    public VideoSourceResponse uploadForEpisode(
            Long episodeId,
            MultipartFile file,
            String label,
            String quality,
            String audioLanguage,
            Boolean primary,
            boolean overwrite
    ) {
        Episode episode = findEpisode(episodeId);
        StorageUploadResponse stored = storageService.storeVideoForEpisode(episode, file, overwrite);

        VideoSourceRequest request = new VideoSourceRequest(
                label,
                SourceType.LOCAL,
                stored.path(),
                stored.mimeType(),
                quality,
                audioLanguage,
                primary,
                stored.size(),
                null
        );

        return createForEpisode(episodeId, request);
    }

    @Transactional
    public VideoSourceResponse update(Long videoSourceId, VideoSourceRequest request) {
        VideoSource source = findVideoSource(videoSourceId);
        apply(source, request, false, true);

        VideoSource saved = videoSourceRepository.save(source);
        catalogVersionService.bump();
        List<Subtitle> subtitles =
                subtitleRepository.findByVideoSourceIdOrderByLanguageCodeAsc(saved.getId());
        return toResponse(saved, subtitles);
    }

    @Transactional
    public void delete(Long videoSourceId) {
        VideoSource source = findVideoSource(videoSourceId);
        videoSourceRepository.delete(source);
        catalogVersionService.bump();
    }

    // ============================================================
    // ADMIN · SUBTÍTULOS
    // ============================================================

    @Transactional
    public SubtitleResponse uploadSubtitle(
            Long videoSourceId,
            MultipartFile file,
            String languageCode,
            String label,
            Boolean defaultSubtitle
    ) {
        VideoSource source = findVideoSource(videoSourceId);
        String language = normalizeLanguage(languageCode);
        SubtitleFormat format = subtitleFormat(file == null ? null : file.getOriginalFilename());

        if (subtitleRepository.existsByVideoSourceIdAndLanguageCodeAndFormat(
                source.getId(), language, format)) {
            throw new ConflictException("Ya existe un subtítulo para ese idioma y formato");
        }

        StorageUploadResponse stored =
                storageService.storeSubtitleForVideo(source, file, language);

        return addSubtitle(videoSourceId, new SubtitleRequest(
                language,
                label,
                format,
                stored.path(),
                defaultSubtitle
        ));
    }

    @Transactional
    public SubtitleResponse addSubtitle(Long videoSourceId, SubtitleRequest request) {
        VideoSource source = findVideoSource(videoSourceId);
        String languageCode = normalizeLanguage(request.languageCode());

        if (subtitleRepository.existsByVideoSourceIdAndLanguageCodeAndFormat(
                videoSourceId, languageCode, request.format())) {
            throw new ConflictException("Ya existe un subtítulo para ese idioma y formato");
        }

        List<Subtitle> existing =
                subtitleRepository.findByVideoSourceIdOrderByLanguageCodeAsc(videoSourceId);
        boolean isDefault = request.defaultSubtitle() != null
                ? request.defaultSubtitle()
                : existing.isEmpty();

        if (isDefault) {
            subtitleRepository.clearDefaultForVideoSource(videoSourceId);
        }

        Subtitle subtitle = new Subtitle();
        subtitle.setVideoSource(source);
        apply(subtitle, request, languageCode, isDefault);
        SubtitleResponse response = toResponse(subtitleRepository.save(subtitle));
        catalogVersionService.bump();
        return response;
    }

    @Transactional
    public SubtitleResponse updateSubtitle(Long subtitleId, SubtitleRequest request) {
        Subtitle subtitle = subtitleRepository.findById(subtitleId)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró el subtítulo " + subtitleId));

        String languageCode = normalizeLanguage(request.languageCode());

        if (subtitleRepository.existsByVideoSourceIdAndLanguageCodeAndFormatAndIdNot(
                subtitle.getVideoSource().getId(), languageCode, request.format(), subtitleId)) {
            throw new ConflictException("Ya existe un subtítulo para ese idioma y formato");
        }

        boolean isDefault = request.defaultSubtitle() != null
                ? request.defaultSubtitle()
                : subtitle.isDefaultSubtitle();

        if (isDefault) {
            subtitleRepository.clearDefaultForVideoSource(subtitle.getVideoSource().getId());
        }

        apply(subtitle, request, languageCode, isDefault);
        SubtitleResponse response = toResponse(subtitleRepository.save(subtitle));
        catalogVersionService.bump();
        return response;
    }

    @Transactional
    public void deleteSubtitle(Long subtitleId) {
        Subtitle subtitle = subtitleRepository.findById(subtitleId)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró el subtítulo " + subtitleId));
        subtitleRepository.delete(subtitle);
        catalogVersionService.bump();
    }

    // ============================================================
    // INTERNOS
    // ============================================================

    private void apply(
            VideoSource source,
            VideoSourceRequest request,
            boolean firstSource,
            boolean updating
    ) {
        String url = request.url() == null ? "" : request.url().trim();
        validateVideoUrl(url, request.sourceType());

        source.setLabel(trimToNull(request.label()));
        source.setSourceType(request.sourceType());
        source.setUrl(url);
        source.setMimeType(defaultMimeType(request.sourceType(), request.mimeType()));
        source.setQuality(trimToNull(request.quality()));
        source.setAudioLanguage(trimToNull(request.audioLanguage()));
        source.setSizeBytes(request.sizeBytes());
        source.setDurationSeconds(request.durationSeconds());

        boolean primary;
        if (request.primary() != null) {
            primary = request.primary();
        } else if (updating) {
            primary = source.isPrimarySource();
        } else {
            primary = firstSource;
        }

        if (primary) {
            if (source.getMedia() != null) {
                videoSourceRepository.clearPrimaryForMedia(source.getMedia().getId());
            }
            if (source.getEpisode() != null) {
                videoSourceRepository.clearPrimaryForEpisode(source.getEpisode().getId());
            }
        }

        source.setPrimarySource(primary);
    }

    private void apply(Subtitle subtitle, SubtitleRequest request, String languageCode, boolean isDefault) {
        String url = request.url() == null ? "" : request.url().trim();
        validateSubtitleUrl(url);

        subtitle.setLanguageCode(languageCode);
        subtitle.setLabel(trimToNull(request.label()));
        subtitle.setFormat(request.format());
        subtitle.setUrl(url);
        subtitle.setDefaultSubtitle(isDefault);
    }

    private void validateVideoUrl(String url, SourceType sourceType) {
        if (url.isBlank()) {
            throw new BadRequestException("La URL o ruta del vídeo es obligatoria");
        }

        if (sourceType == SourceType.URL) {
            if (!isHttpUrl(url)) {
                throw new BadRequestException("La URL del vídeo debe empezar por http:// o https://");
            }
            return;
        }

        validateRelativePath(url, "La ruta local del vídeo");
    }

    private void validateSubtitleUrl(String url) {
        if (url.isBlank()) {
            throw new BadRequestException("La URL o ruta del subtítulo es obligatoria");
        }

        if (url.startsWith("http://") || url.startsWith("https://")) {
            return;
        }

        validateRelativePath(url, "La ruta local del subtítulo");
    }

    private void validateRelativePath(String url, String label) {
        String normalized = url.replace('\\', '/');

        if (normalized.startsWith("/")
                || normalized.matches("^[A-Za-z]:.*")
                || normalized.equals("..")
                || normalized.startsWith("../")
                || normalized.contains("/../")) {
            throw new BadRequestException(label + " debe ser relativa al directorio de medios y no puede salir de él");
        }
    }

    private boolean isHttpUrl(String value) {
        try {
            URI uri = URI.create(value);
            String scheme = uri.getScheme();
            return scheme != null
                    && (scheme.equalsIgnoreCase("http") || scheme.equalsIgnoreCase("https"))
                    && uri.getHost() != null;
        } catch (IllegalArgumentException ex) {
            return false;
        }
    }

    private String defaultMimeType(SourceType sourceType, String mimeType) {
        String value = trimToNull(mimeType);
        if (value != null) {
            return value;
        }
        return sourceType == SourceType.LOCAL ? "video/mp4" : null;
    }

    private String normalizeLanguage(String languageCode) {
        if (languageCode == null || languageCode.isBlank()) {
            throw new BadRequestException("El código de idioma es obligatorio");
        }
        return languageCode.trim().toLowerCase(Locale.ROOT);
    }

    private VideoSource findVideoSource(Long id) {
        return videoSourceRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró la fuente de vídeo " + id));
    }

    private Media findMedia(Long id) {
        return mediaRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró el título " + id));
    }

    private Episode findEpisode(Long id) {
        return episodeRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró el episodio " + id));
    }

    private SubtitleFormat subtitleFormat(String filename) {
        String name = filename == null ? "" : filename.toLowerCase(Locale.ROOT);
        int dot = name.lastIndexOf('.');
        String extension = dot < 0 ? "" : name.substring(dot + 1);

        return switch (extension) {
            case "vtt", "srt" -> SubtitleFormat.VTT;
            case "ass" -> SubtitleFormat.ASS;
            case "ssa" -> SubtitleFormat.SSA;
            default -> throw new BadRequestException(
                    "El subtítulo debe ser un archivo vtt, srt, ass o ssa");
        };
    }

    private Map<Long, List<Subtitle>> subtitlesBySource(List<VideoSource> sources) {
        if (sources.isEmpty()) {
            return Map.of();
        }

        List<Long> sourceIds = sources.stream().map(VideoSource::getId).toList();
        List<Subtitle> subtitles =
                subtitleRepository.findByVideoSourceIdInOrderByLanguageCodeAsc(sourceIds);

        Map<Long, List<Subtitle>> result = new HashMap<>();
        for (Subtitle subtitle : subtitles) {
            result.computeIfAbsent(subtitle.getVideoSource().getId(), key -> new ArrayList<>())
                    .add(subtitle);
        }
        return result;
    }

    private VideoSourceResponse toResponse(VideoSource source, List<Subtitle> subtitles) {
        return new VideoSourceResponse(
                source.getId(),
                source.getLabel(),
                source.getSourceType(),
                source.getQuality(),
                source.getAudioLanguage(),
                source.getMimeType(),
                source.isPrimarySource(),
                urlBuilder.stream(source.getId()),
                source.getDurationSeconds(),
                source.getSizeBytes(),
                subtitles.stream().map(this::toResponse).toList()
        );
    }

    private SubtitleResponse toResponse(Subtitle subtitle) {
        return new SubtitleResponse(
                subtitle.getId(),
                subtitle.getLanguageCode(),
                subtitle.getLabel(),
                subtitle.getFormat(),
                urlBuilder.subtitle(subtitle.getId()),
                subtitle.isDefaultSubtitle()
        );
    }

    private String trimToNull(String value) {
        if (value == null) {
            return null;
        }
        String trimmed = value.trim();
        return trimmed.isEmpty() ? null : trimmed;
    }
}
