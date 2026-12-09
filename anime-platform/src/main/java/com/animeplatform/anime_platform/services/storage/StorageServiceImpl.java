package com.animeplatform.anime_platform.services.storage;

import com.animeplatform.anime_platform.config.StorageConfig;
import com.animeplatform.anime_platform.config.exceptions.BadRequestException;
import com.animeplatform.anime_platform.config.exceptions.ConflictException;
import com.animeplatform.anime_platform.config.exceptions.ResourceNotFoundException;
import com.animeplatform.anime_platform.dtos.StorageEntryResponse;
import com.animeplatform.anime_platform.dtos.StorageUploadResponse;
import com.animeplatform.anime_platform.models.Episode;
import com.animeplatform.anime_platform.models.Media;
import com.animeplatform.anime_platform.models.VideoSource;
import jakarta.annotation.PostConstruct;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.regex.Pattern;
import java.util.stream.Stream;

@Service
@RequiredArgsConstructor
public class StorageServiceImpl implements StorageService {

    private static final Set<String> VIDEO_EXTENSIONS =
            Set.of("mp4", "webm", "mkv", "m4v", "mov", "ogv");
    private static final Set<String> SUBTITLE_EXTENSIONS =
            Set.of("vtt", "srt", "ass", "ssa");
    private static final Pattern UNSAFE_FILENAME =
            Pattern.compile("[^a-zA-Z0-9._ -]");
    private static final Pattern LANGUAGE_CODE =
            Pattern.compile("[^a-z0-9-]");
    private static final Pattern SRT_TIMESTAMP = Pattern.compile(
            "(?m)^(\\d{2}:\\d{2}:\\d{2}),(\\d{3}) --> (\\d{2}:\\d{2}:\\d{2}),(\\d{3})(.*)$"
    );

    private final StorageConfig storageConfig;

    @PostConstruct
    void initialize() {
        try {
            Files.createDirectories(root());
        } catch (IOException ex) {
            throw new IllegalStateException(
                    "No se pudo crear el directorio de medios: " + root(), ex);
        }
    }

    // ============================================================
    // GESTOR DE ARCHIVOS
    // ============================================================

    @Override
    public List<StorageEntryResponse> list(String relativePath) {
        Path directory = resolve(relativePath);

        if (!Files.exists(directory)) {
            throw new ResourceNotFoundException("La carpeta no existe: " + displayPath(relativePath));
        }
        if (!Files.isDirectory(directory)) {
            throw new BadRequestException("La ruta indicada no es una carpeta");
        }

        try (Stream<Path> entries = Files.list(directory)) {
            return entries
                    .map(this::toEntry)
                    .sorted(Comparator
                            .comparing(StorageEntryResponse::directory).reversed()
                            .thenComparing(entry -> entry.name().toLowerCase(Locale.ROOT)))
                    .toList();
        } catch (IOException ex) {
            throw new BadRequestException("No se pudo leer la carpeta de medios");
        }
    }
    @Override
    public StorageEntryResponse createFolder(String relativePath) {
        String normalized = displayPath(relativePath);
        if (normalized.isBlank()) {
            throw new BadRequestException("Indica el nombre de la carpeta que quieres crear");
        }

        Path folder = resolve(normalized);
        if (Files.exists(folder)) {
            throw new ConflictException("Ya existe un archivo o carpeta con esa ruta");
        }

        try {
            Files.createDirectories(folder);
            return toEntry(folder);
        } catch (IOException ex) {
            throw new BadRequestException("No se pudo crear la carpeta");
        }
    }
    @Override
    public void delete(String relativePath) {
        String normalized = displayPath(relativePath);
        if (normalized.isBlank()) {
            throw new BadRequestException("No se puede eliminar la carpeta raíz de medios");
        }

        Path target = resolve(normalized);
        if (!Files.exists(target)) {
            throw new ResourceNotFoundException("La ruta no existe: " + normalized);
        }

        try (Stream<Path> walk = Files.walk(target)) {
            for (Path path : walk.sorted(Comparator.reverseOrder()).toList()) {
                Files.delete(path);
            }
        } catch (IOException ex) {
            throw new BadRequestException(
                    "No se pudo eliminar el archivo o carpeta. Comprueba los permisos");
        }
    }
    @Override
    public StorageUploadResponse upload(
            String directory,
            MultipartFile file,
            boolean overwrite
    ) {
        validateFile(file);

        String original = safeFilename(file.getOriginalFilename(), "archivo");
        String extension = extension(original);
        if (!VIDEO_EXTENSIONS.contains(extension) && !SUBTITLE_EXTENSIONS.contains(extension)) {
            throw new BadRequestException(
                    "Solo se permite subir vídeos (mp4, webm, mkv, m4v, mov, ogv) "
                            + "o subtítulos (vtt, srt, ass, ssa)");
        }

        Path target = resolve(directory).resolve(original);
        ensureInsideRoot(target);
        write(file, target, overwrite);

        return toUploadResponse(target);
    }

    // ============================================================
    // SUBIDAS ASOCIADAS AL CATÁLOGO
    // ============================================================
    @Override
    public StorageUploadResponse storeVideoForMedia(
            Media media,
            MultipartFile file,
            boolean overwrite
    ) {
        validateFile(file);

        String original = safeFilename(file.getOriginalFilename(), media.getSlug());
        String extension = videoExtension(original);
        String base = safeFilename(media.getSlug(), "video");

        Path target = mediaDirectory(media).resolve(base + "." + extension);
        ensureInsideRoot(target);
        write(file, target, overwrite);

        return toUploadResponse(target);
    }
    @Override
    public StorageUploadResponse storeVideoForEpisode(
            Episode episode,
            MultipartFile file,
            boolean overwrite
    ) {
        validateFile(file);

        Media media = episode.getSeason().getMedia();
        String original = safeFilename(file.getOriginalFilename(), "episodio");
        String extension = videoExtension(original);

        String folderName = episode.getSeason().getSeasonNumber() == null
                || episode.getSeason().getSeasonNumber() == 0
                ? "especiales"
                : "temporada-" + pad(episode.getSeason().getSeasonNumber());

        String base = "s" + pad(episode.getSeason().getSeasonNumber())
                + "e" + pad(episode.getEpisodeNumber());

        Path target = mediaDirectory(media)
                .resolve(folderName)
                .resolve(base + "." + extension);
        ensureInsideRoot(target);
        write(file, target, overwrite);

        return toUploadResponse(target);
    }
    @Override
    public StorageUploadResponse storeSubtitleForVideo(
            VideoSource videoSource,
            MultipartFile file,
            String languageCode
    ) {
        validateFile(file);

        String language = sanitizeLanguage(languageCode);
        String original = safeFilename(file.getOriginalFilename(), "subtitulo");
        String extension = extension(original);

        if (!SUBTITLE_EXTENSIONS.contains(extension)) {
            throw new BadRequestException(
                    "El subtítulo debe ser un archivo vtt, srt, ass o ssa");
        }

        Path videoFile = resolve(videoSource.getUrl());
        String videoName = videoFile.getFileName().toString();
        int dot = videoName.lastIndexOf('.');
        String base = dot > 0 ? videoName.substring(0, dot) : videoName;
        Path directory = videoFile.getParent();

        boolean convert = extension.equals("srt");
        String outputExtension = convert ? "vtt" : extension;
        Path target = directory.resolve(base + "." + language + "." + outputExtension);
        ensureInsideRoot(target);

        if (Files.exists(target)) {
            throw new ConflictException(
                    "Ya existe un subtítulo para ese idioma junto al vídeo");
        }

        try {
            if (convert) {
                byte[] bytes = file.getBytes();
                String vtt = srtToVtt(new String(bytes, StandardCharsets.UTF_8));
                Files.writeString(target, vtt, StandardCharsets.UTF_8);
            } else {
                try (InputStream input = file.getInputStream()) {
                    Files.copy(input, target);
                }
            }
        } catch (IOException ex) {
            throw new BadRequestException("No se pudo guardar el subtítulo");
        }

        return toUploadResponse(target);
    }

    // ============================================================
    // AUXILIARES
    // ============================================================
    @Override
    public Path resolve(String relativePath) {
        Path root = root();
        String value = relativePath == null ? "" : relativePath.trim().replace('\\', '/');

        if (value.startsWith("/") || value.matches("^[A-Za-z]:.*")) {
            throw new BadRequestException("La ruta debe ser relativa al directorio de medios");
        }

        Path resolved = root.resolve(value).normalize();
        ensureInsideRoot(resolved);
        return resolved;
    }

    private Path root() {
        return storageConfig.getRoot().toAbsolutePath().normalize();
    }

    private Path mediaDirectory(Media media) {
        String category = media.getCategory() == null
                ? "otros"
                : media.getCategory().name().toLowerCase(Locale.ROOT).replace('_', '-');
        String year = media.getReleaseYear() == null
                ? "sin-anio"
                : String.valueOf(media.getReleaseYear());
        String slug = safeFilename(media.getSlug(), "titulo");

        return root()
                .resolve("videos")
                .resolve(category)
                .resolve(year)
                .resolve(slug)
                .normalize();
    }

    private void ensureInsideRoot(Path path) {
        Path root = root();
        if (!path.normalize().startsWith(root)) {
            throw new BadRequestException(
                    "La ruta no puede salir del directorio de medios");
        }
    }

    private void validateFile(MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw new BadRequestException("El archivo está vacío");
        }
    }

    private void write(MultipartFile file, Path target, boolean overwrite) {
        try {
            Files.createDirectories(target.getParent());
            if (Files.exists(target) && !overwrite) {
                throw new ConflictException(
                        "Ya existe un archivo con ese nombre. Marca 'sobrescribir' "
                                + "o usa otro nombre");
            }
            if (overwrite) {
                try (InputStream input = file.getInputStream()) {
                    Files.copy(input, target, StandardCopyOption.REPLACE_EXISTING);
                }
            } else {
                try (InputStream input = file.getInputStream()) {
                    Files.copy(input, target);
                }
            }
        } catch (ConflictException ex) {
            throw ex;
        } catch (IOException ex) {
            throw new BadRequestException(
                    "No se pudo guardar el archivo. Comprueba los permisos del directorio");
        }
    }

    private StorageEntryResponse toEntry(Path path) {
        String name = path.getFileName().toString();
        boolean directory = Files.isDirectory(path);
        long size = 0;
        OffsetDateTime modified = null;

        try {
            size = directory ? 0 : Files.size(path);
            modified = OffsetDateTime.ofInstant(
                    Files.getLastModifiedTime(path).toInstant(), ZoneOffset.UTC);
        } catch (IOException ignored) {
            // Los metadatos son opcionales.
        }

        return new StorageEntryResponse(name, toRelative(path), directory, size, modified);
    }

    private StorageUploadResponse toUploadResponse(Path path) {
        try {
            String mimeType = Files.probeContentType(path);
            if (mimeType == null || mimeType.isBlank()) {
                mimeType = mimeTypeForExtension(extension(path.getFileName().toString()));
            }

            return new StorageUploadResponse(
                    path.getFileName().toString(),
                    toRelative(path),
                    Files.size(path),
                    mimeType
            );
        } catch (IOException ex) {
            throw new BadRequestException("El archivo se guardó, pero no se pudieron leer sus datos");
        }
    }

    private String mimeTypeForExtension(String extension) {
        return switch (extension) {
            case "mp4", "m4v" -> "video/mp4";
            case "webm" -> "video/webm";
            case "mkv" -> "video/x-matroska";
            case "mov" -> "video/quicktime";
            case "ogv" -> "video/ogg";
            case "vtt" -> "text/vtt";
            case "srt" -> "application/x-subrip";
            case "ass", "ssa" -> "text/x-ssa";
            default -> "application/octet-stream";
        };
    }

    private String toRelative(Path path) {
        return root().relativize(path.toAbsolutePath().normalize())
                .toString()
                .replace('\\', '/');
    }

    private String displayPath(String relativePath) {
        return relativePath == null ? "" : relativePath.trim().replace('\\', '/');
    }

    private String safeFilename(String value, String fallback) {
        String name = value == null ? "" : value.trim().replace('\\', '/');
        int slash = name.lastIndexOf('/');
        if (slash >= 0) {
            name = name.substring(slash + 1);
        }
        name = UNSAFE_FILENAME.matcher(name).replaceAll("-").trim();
        if (name.isBlank() || name.equals(".") || name.equals("..")) {
            name = fallback;
        }
        return name;
    }

    private String sanitizeLanguage(String languageCode) {
        String language = languageCode == null
                ? ""
                : languageCode.trim().toLowerCase(Locale.ROOT);
        language = LANGUAGE_CODE.matcher(language).replaceAll("");

        if (language.isBlank()) {
            throw new BadRequestException("El código de idioma del subtítulo es obligatorio");
        }
        return language;
    }

    private String extension(String filename) {
        int dot = filename.lastIndexOf('.');
        if (dot < 0 || dot == filename.length() - 1) {
            return "";
        }
        return filename.substring(dot + 1).toLowerCase(Locale.ROOT);
    }

    private String videoExtension(String filename) {
        String extension = extension(filename);
        if (!VIDEO_EXTENSIONS.contains(extension)) {
            throw new BadRequestException(
                    "El vídeo debe tener una extensión mp4, webm, mkv, m4v, mov u ogv");
        }
        return extension;
    }

    private String pad(Integer value) {
        return String.format("%02d", value == null ? 0 : value);
    }

    private String srtToVtt(String content) {
        String normalized = content
                .replace("\uFEFF", "")
                .replace("\r\n", "\n")
                .replace('\r', '\n');

        if (!normalized.startsWith("WEBVTT")) {
            normalized = "WEBVTT\n\n" + normalized;
        }

        return SRT_TIMESTAMP.matcher(normalized)
                .replaceAll("$1.$2 --> $3.$4$5");
    }
}
