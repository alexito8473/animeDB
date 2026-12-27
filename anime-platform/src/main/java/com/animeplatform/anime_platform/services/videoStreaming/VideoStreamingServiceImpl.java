package com.animeplatform.anime_platform.services.videoStreaming;

import com.animeplatform.anime_platform.config.StorageConfig;
import com.animeplatform.anime_platform.config.exceptions.ResourceNotFoundException;
import com.animeplatform.anime_platform.models.Subtitle;
import com.animeplatform.anime_platform.models.VideoSource;
import com.animeplatform.anime_platform.models.enums.SourceType;
import com.animeplatform.anime_platform.models.enums.SubtitleFormat;
import com.animeplatform.anime_platform.repositories.SubtitleRepository;
import com.animeplatform.anime_platform.repositories.VideoSourceRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.InputStreamResource;
import org.springframework.http.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.web.util.UriComponentsBuilder;

import java.io.FilterInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.regex.Matcher;

@Service
@RequiredArgsConstructor
public class VideoStreamingServiceImpl implements VideoStreamingService {

    private final VideoSourceRepository videoSourceRepository;
    private final SubtitleRepository subtitleRepository;
    private final StorageConfig storageConfig;

    /*
     * En Docker, Caddy sirve /media directamente desde el volumen y Spring solo
     * responde con un 302. Así los bytes del vídeo no consumen hilos ni heap de
     * la JVM. En desarrollo sin gateway se deja en false y se mantiene el
     * streaming clásico con Range.
     */
    @Value("${app.media.direct-delivery:false}")
    private boolean directDelivery;

    @Value("${app.media.public-prefix:/media}")
    private String mediaPublicPrefix;

    // ============================================================
    // VÍDEO
    // ============================================================

    @Transactional(readOnly = true)
    @Override
    public ResponseEntity<?> stream(Long videoSourceId, String rangeHeader) {
        VideoSource source = videoSourceRepository.findById(videoSourceId)
                .orElseThrow(() -> new ResourceNotFoundException(
                        "No se encontró la fuente de vídeo " + videoSourceId));

        if (source.getSourceType() == SourceType.URL) {
            return redirect(source.getUrl());
        }

        Path file = resolveLocalFile(source.getUrl());
        if (directDelivery) {
            return redirectToMedia(file);
        }
        return streamFile(file, source.getMimeType(), rangeHeader);
    }

    // ============================================================
    // SUBTÍTULOS
    // ============================================================

    @Transactional(readOnly = true)
    @Override
    public ResponseEntity<?> streamSubtitle(Long subtitleId) {
        Subtitle subtitle = subtitleRepository.findById(subtitleId)
                .orElseThrow(() -> new ResourceNotFoundException(
                        "No se encontró el subtítulo " + subtitleId));

        if (isHttpUrl(subtitle.getUrl())) {
            return redirect(subtitle.getUrl());
        }

        Path file = resolveLocalFile(subtitle.getUrl());

        try {
            byte[] bytes = Files.readAllBytes(file);
            return ResponseEntity.ok()
                    .contentType(subtitleMediaType(subtitle.getFormat()))
                    .contentLength(bytes.length)
                    .header("X-Content-Type-Options", "nosniff")
                    .header(HttpHeaders.CACHE_CONTROL, "public, max-age=3600")
                    .body(bytes);
        } catch (IOException ex) {
            throw new ResponseStatusException(
                    HttpStatus.INTERNAL_SERVER_ERROR,
                    "No se pudo leer el subtítulo",
                    ex
            );
        }
    }

    // ============================================================
    // INTERNOS
    // ============================================================

    private ResponseEntity<InputStreamResource> streamFile(
            Path file,
            String mimeType,
            String rangeHeader
    ) {
        try {
            long fileSize = Files.size(file);
            MediaType contentType = parseMediaType(mimeType, "video/mp4");

            if (rangeHeader == null || rangeHeader.isBlank()) {
                InputStream input = openFileStream(file);
                return ResponseEntity.ok()
                        .header(HttpHeaders.ACCEPT_RANGES, "bytes")
                        .header(HttpHeaders.CACHE_CONTROL, "public, max-age=3600")
                        .header("X-Content-Type-Options", "nosniff")
                        .contentType(contentType)
                        .contentLength(fileSize)
                        .body(new InputStreamResource(input));
            }

            Matcher matcher = RANGE_PATTERN.matcher(rangeHeader.trim());
            if (!matcher.matches() || fileSize == 0) {
                return rangeNotSatisfiable(fileSize);
            }

            String startText = matcher.group(1);
            String endText = matcher.group(2);

            if (startText.isEmpty() && endText.isEmpty()) {
                return rangeNotSatisfiable(fileSize);
            }

            long start;
            long end;

            try {
                if (startText.isEmpty()) {
                    long suffixLength = Long.parseLong(endText);
                    if (suffixLength <= 0) {
                        return rangeNotSatisfiable(fileSize);
                    }
                    start = Math.max(0, fileSize - suffixLength);
                    end = fileSize - 1;
                } else {
                    start = Long.parseLong(startText);
                    end = endText.isEmpty() ? fileSize - 1 : Long.parseLong(endText);
                }
            } catch (NumberFormatException ex) {
                return rangeNotSatisfiable(fileSize);
            }

            if (start < 0 || start >= fileSize || end < start) {
                return rangeNotSatisfiable(fileSize);
            }

            end = Math.min(end, fileSize - 1);
            long contentLength = end - start + 1;

            InputStream input = openRangeStream(file, start, contentLength);

            return ResponseEntity.status(HttpStatus.PARTIAL_CONTENT)
                    .header(HttpHeaders.ACCEPT_RANGES, "bytes")
                    .header(HttpHeaders.CONTENT_RANGE, "bytes " + start + "-" + end + "/" + fileSize)
                    .header(HttpHeaders.CACHE_CONTROL, "public, max-age=3600")
                    .header("X-Content-Type-Options", "nosniff")
                    .contentType(contentType)
                    .contentLength(contentLength)
                    .body(new InputStreamResource(input));

        } catch (IOException ex) {
            throw new ResponseStatusException(
                    HttpStatus.INTERNAL_SERVER_ERROR,
                    "No se pudo transmitir el vídeo",
                    ex
            );
        }
    }

    private ResponseEntity<Void> redirectToMedia(Path file) {
        Path root = storageConfig.getRoot().toAbsolutePath().normalize();
        String relative = root.relativize(file).toString().replace('\\', '/');

        String prefix = mediaPublicPrefix == null || mediaPublicPrefix.isBlank()
                ? "/media"
                : mediaPublicPrefix;
        if (!prefix.startsWith("/")) {
            prefix = "/" + prefix;
        }
        prefix = prefix.replaceAll("/+$", "");

        String location = UriComponentsBuilder.fromPath(prefix)
                .path("/")
                .path(relative)
                .build()
                .encode()
                .toUriString();

        return ResponseEntity.status(HttpStatus.FOUND)
                .location(URI.create(location))
                .cacheControl(CacheControl.maxAge(Duration.ofMinutes(5)).cachePublic())
                .build();
    }

    /**
     * Punto de apertura del archivo local. Se aísla para poder verificar en
     * pruebas que el flujo se cierra si falla la preparación del rango.
     */
    protected InputStream openFileStream(Path file) throws IOException {
        return Files.newInputStream(file);
    }

    private InputStream openRangeStream(Path file, long start, long contentLength) throws IOException {
        InputStream input = openFileStream(file);
        try {
            if (start > 0) {
                input.skipNBytes(start);
            }
            return new LimitedInputStream(input, contentLength);
        } catch (IOException | RuntimeException ex) {
            try {
                input.close();
            } catch (IOException ignored) {
                // Se propaga el error original.
            }
            throw ex;
        }
    }

    private ResponseEntity<InputStreamResource> rangeNotSatisfiable(long fileSize) {
        return ResponseEntity.status(HttpStatus.REQUESTED_RANGE_NOT_SATISFIABLE)
                .header(HttpHeaders.CONTENT_RANGE, "bytes */" + fileSize)
                .build();
    }

    private ResponseEntity<Void> redirect(String url) {
        if (!isHttpUrl(url)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "La URL externa no es válida");
        }

        return ResponseEntity.status(HttpStatus.TEMPORARY_REDIRECT)
                .location(URI.create(url))
                .build();
    }

    private Path resolveLocalFile(String storedPath) {
        if (storedPath == null || storedPath.isBlank()) {
            throw new ResourceNotFoundException("La ruta del archivo está vacía");
        }

        Path root = storageConfig.getRoot().toAbsolutePath().normalize();
        Path relative = Path.of(storedPath);

        if (relative.isAbsolute()) {
            throw new ResponseStatusException(
                    HttpStatus.FORBIDDEN,
                    "Las rutas absolutas no están permitidas"
            );
        }

        Path file = root.resolve(relative).normalize();

        if (!file.startsWith(root)) {
            throw new ResponseStatusException(
                    HttpStatus.FORBIDDEN,
                    "La ruta del archivo está fuera del directorio permitido"
            );
        }

        if (!Files.exists(file)) {
            throw new ResourceNotFoundException("El archivo no existe: " + storedPath);
        }
        if (!Files.isRegularFile(file)) {
            throw new ResourceNotFoundException("La ruta no es un archivo normal: " + storedPath);
        }
        if (!Files.isReadable(file)) {
            throw new ResponseStatusException(
                    HttpStatus.FORBIDDEN,
                    "No hay permisos para leer el archivo: " + storedPath
            );
        }

        return file;
    }

    private MediaType subtitleMediaType(SubtitleFormat format) {
        return switch (format) {
            case VTT -> new MediaType("text", "vtt", StandardCharsets.UTF_8);
            case SRT -> new MediaType("application", "x-subrip", StandardCharsets.UTF_8);
            case ASS, SSA -> new MediaType("text", "x-ssa", StandardCharsets.UTF_8);
        };
    }

    private MediaType parseMediaType(String value, String fallback) {
        try {
            return MediaType.parseMediaType(
                    value == null || value.isBlank() ? fallback : value
            );
        } catch (IllegalArgumentException ex) {
            return MediaType.parseMediaType(fallback);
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

    private static final class LimitedInputStream extends FilterInputStream {

        private long remaining;

        private LimitedInputStream(InputStream input, long remaining) {
            super(input);
            this.remaining = remaining;
        }

        @Override
        public int read() throws IOException {
            if (remaining <= 0) {
                return -1;
            }
            int value = super.read();
            if (value != -1) {
                remaining--;
            }
            return value;
        }

        @Override
        public int read(byte[] buffer, int offset, int length) throws IOException {
            if (remaining <= 0) {
                return -1;
            }
            int read = super.read(buffer, offset, (int) Math.min(length, remaining));
            if (read > 0) {
                remaining -= read;
            }
            return read;
        }
    }
}

