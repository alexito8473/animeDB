package com.animeplatform.anime_platform;

import com.animeplatform.anime_platform.config.StorageConfig;
import com.animeplatform.anime_platform.models.VideoSource;
import com.animeplatform.anime_platform.models.enums.SourceType;
import com.animeplatform.anime_platform.repositories.SubtitleRepository;
import com.animeplatform.anime_platform.repositories.VideoSourceRepository;
import com.animeplatform.anime_platform.services.videoStreaming.VideoStreamingServiceImpl;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.core.io.InputStreamResource;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.server.ResponseStatusException;

import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Optional;
import java.util.concurrent.atomic.AtomicBoolean;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

class VideoStreamingServiceTests {

    @TempDir
    Path storageRoot;

    @Test
    void rangeResponseReturnsRequestedBytes() throws Exception {
        Files.writeString(storageRoot.resolve("video.mp4"), "0123456789");
        VideoSourceRepository repository = mock(VideoSourceRepository.class);
        when(repository.findById(1L)).thenReturn(Optional.of(localSource("video.mp4")));
        VideoStreamingServiceImpl service = service(repository);

        ResponseEntity<?> response = service.stream(1L, "bytes=2-5");

        assertThat(response.getStatusCode()).isEqualTo(HttpStatus.PARTIAL_CONTENT);
        assertThat(response.getHeaders().getFirst("Content-Range")).isEqualTo("bytes 2-5/10");
        assertThat(response.getHeaders().getContentLength()).isEqualTo(4L);
        try (InputStream input = ((InputStreamResource) response.getBody()).getInputStream()) {
            assertThat(new String(input.readAllBytes(), StandardCharsets.UTF_8)).isEqualTo("2345");
            assertThat(input.read()).isEqualTo(-1);
        }
    }

    @Test
    void fullResponseReturnsWholeFile() throws Exception {
        Files.writeString(storageRoot.resolve("video.mp4"), "0123456789");
        VideoSourceRepository repository = mock(VideoSourceRepository.class);
        when(repository.findById(1L)).thenReturn(Optional.of(localSource("video.mp4")));
        VideoStreamingServiceImpl service = service(repository);

        ResponseEntity<?> response = service.stream(1L, null);

        assertThat(response.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(response.getHeaders().getContentLength()).isEqualTo(10L);
        try (InputStream input = ((InputStreamResource) response.getBody()).getInputStream()) {
            assertThat(new String(input.readAllBytes(), StandardCharsets.UTF_8)).isEqualTo("0123456789");
        }
    }

    @Test
    void closesStreamWhenRangePreparationFails() throws Exception {
        Files.writeString(storageRoot.resolve("video.mp4"), "0123456789");
        VideoSourceRepository repository = mock(VideoSourceRepository.class);
        when(repository.findById(1L)).thenReturn(Optional.of(localSource("video.mp4")));

        AtomicBoolean closed = new AtomicBoolean(false);
        InputStream failing = new ByteArrayInputStream(new byte[16]) {
            @Override
            public void skipNBytes(long n) throws IOException {
                throw new IOException("No se pudo posicionar el rango");
            }

            @Override
            public void close() throws IOException {
                closed.set(true);
                super.close();
            }
        };

        VideoStreamingServiceImpl service = new VideoStreamingServiceImpl(
                repository, mock(SubtitleRepository.class), storage()) {
            @Override
            protected InputStream openFileStream(Path file) {
                return failing;
            }
        };

        assertThatThrownBy(() -> service.stream(1L, "bytes=5-9"))
                .isInstanceOfSatisfying(ResponseStatusException.class, ex -> {
                    assertThat(ex.getStatusCode().value())
                            .isEqualTo(HttpStatus.INTERNAL_SERVER_ERROR.value());
                });
        assertThat(closed).isTrue();
    }

    @Test
    void invalidRangeReturnsRequestedRangeNotSatisfiable() throws Exception {
        Files.writeString(storageRoot.resolve("video.mp4"), "0123456789");
        VideoSourceRepository repository = mock(VideoSourceRepository.class);
        when(repository.findById(1L)).thenReturn(Optional.of(localSource("video.mp4")));

        ResponseEntity<?> response = service(repository).stream(1L, "bytes=20-30");

        assertThat(response.getStatusCode()).isEqualTo(HttpStatus.REQUESTED_RANGE_NOT_SATISFIABLE);
        assertThat(response.getHeaders().getFirst("Content-Range")).isEqualTo("bytes */10");
    }

    private VideoStreamingServiceImpl service(VideoSourceRepository repository) {
        return new VideoStreamingServiceImpl(
                repository, mock(SubtitleRepository.class), storage());
    }

    private StorageConfig storage() {
        StorageConfig config = new StorageConfig();
        config.setRoot(storageRoot);
        return config;
    }

    private VideoSource localSource(String path) {
        VideoSource source = new VideoSource();
        source.setSourceType(SourceType.LOCAL);
        source.setUrl(path);
        source.setMimeType("video/mp4");
        return source;
    }
}
