package com.animeplatform.anime_platform;

import com.animeplatform.anime_platform.dtos.EpisodeResponse;
import com.animeplatform.anime_platform.dtos.MediaDetailResponse;
import com.animeplatform.anime_platform.dtos.VideoSourceResponse;
import com.animeplatform.anime_platform.models.Episode;
import com.animeplatform.anime_platform.models.Genre;
import com.animeplatform.anime_platform.models.ImageAsset;
import com.animeplatform.anime_platform.models.Media;
import com.animeplatform.anime_platform.models.Season;
import com.animeplatform.anime_platform.models.Subtitle;
import com.animeplatform.anime_platform.models.VideoSource;
import com.animeplatform.anime_platform.models.enums.EpisodeStatus;
import com.animeplatform.anime_platform.models.enums.ImageType;
import com.animeplatform.anime_platform.models.enums.MediaCategory;
import com.animeplatform.anime_platform.models.enums.MediaFormat;
import com.animeplatform.anime_platform.models.enums.MediaStatus;
import com.animeplatform.anime_platform.models.enums.SourceType;
import com.animeplatform.anime_platform.models.enums.SubtitleFormat;
import com.animeplatform.anime_platform.repositories.EpisodeRepository;
import com.animeplatform.anime_platform.repositories.GenreRepository;
import com.animeplatform.anime_platform.repositories.ImageAssetRepository;
import com.animeplatform.anime_platform.repositories.MediaRepository;
import com.animeplatform.anime_platform.repositories.SeasonRepository;
import com.animeplatform.anime_platform.repositories.SubtitleRepository;
import com.animeplatform.anime_platform.repositories.VideoSourceRepository;
import com.animeplatform.anime_platform.services.image.ImageService;
import com.animeplatform.anime_platform.services.media.MediaService;
import com.animeplatform.anime_platform.services.season.SeasonService;
import com.animeplatform.anime_platform.services.videoStreaming.VideoStreamingService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Set;

import static org.assertj.core.api.Assertions.assertThat;

@SpringBootTest
@ActiveProfiles("test")
@Transactional
class CatalogServiceTests {

    @Autowired
    private MediaRepository mediaRepository;

    @Autowired
    private GenreRepository genreRepository;

    @Autowired
    private SeasonRepository seasonRepository;

    @Autowired
    private EpisodeRepository episodeRepository;

    @Autowired
    private ImageAssetRepository imageAssetRepository;

    @Autowired
    private VideoSourceRepository videoSourceRepository;

    @Autowired
    private SubtitleRepository subtitleRepository;

    @Autowired
    private MediaService mediaService;

    @Autowired
    private SeasonService seasonService;

    @Autowired
    private ImageService imageService;

    @Autowired
    private VideoStreamingService streamingService;

    @Test
    void catalogMapsSeasonsEpisodesImagesAndVideos() throws Exception {
        Genre genre = new Genre();
        genre.setName("Aventura");
        genre.setSlug("aventura");
        genre = genreRepository.save(genre);

        Media media = new Media();
        media.setCategory(MediaCategory.ANIME);
        media.setFormat(MediaFormat.SERIES);
        media.setTitle("Título de prueba");
        media.setSlug("titulo-de-prueba");
        media.setStatus(MediaStatus.ONGOING);
        media.setMinAge(13);
        media.setReleaseYear(2026);
        media.setEpisodeDurationMinutes(24);
        media.setGenres(Set.of(genre));
        media = mediaRepository.save(media);

        Season season = new Season();
        season.setMedia(media);
        season.setSeasonNumber(1);
        season.setTitle("Temporada 1");
        season = seasonRepository.save(season);

        Episode episode = new Episode();
        episode.setSeason(season);
        episode.setEpisodeNumber(1);
        episode.setTitle("Episodio 1");
        episode.setStatus(EpisodeStatus.ACTIVE);
        episode = episodeRepository.save(episode);

        ImageAsset poster = new ImageAsset();
        poster.setMedia(media);
        poster.setImageType(ImageType.POSTER);
        poster.setImageData("<svg/>".getBytes(StandardCharsets.UTF_8));
        poster.setMimeType("image/svg+xml");
        poster.setSortOrder(0);
        poster = imageAssetRepository.save(poster);

        VideoSource video = new VideoSource();
        video.setEpisode(episode);
        video.setSourceType(SourceType.LOCAL);
        video.setUrl("videos/anime/2026/titulo-de-prueba/temporada-01/s01e01.mp4");
        video.setMimeType("video/mp4");
        video.setQuality("1080p");
        video.setPrimarySource(true);
        video = videoSourceRepository.save(video);

        Subtitle subtitle = new Subtitle();
        subtitle.setVideoSource(video);
        subtitle.setLanguageCode("es");
        subtitle.setLabel("Español");
        subtitle.setFormat(SubtitleFormat.VTT);
        subtitle.setUrl("videos/anime/2026/titulo-de-prueba/temporada-01/s01e01.es.vtt");
        subtitle.setDefaultSubtitle(true);
        subtitleRepository.save(subtitle);

        MediaDetailResponse detail = mediaService.getBySlug("titulo-de-prueba");

        assertThat(detail.title()).isEqualTo("Título de prueba");
        assertThat(detail.posterUrl()).startsWith("/api/images/" + poster.getId());
        assertThat(detail.genres()).hasSize(1);
        assertThat(detail.seasons()).hasSize(1);
        assertThat(detail.seasons().getFirst().episodeCount()).isEqualTo(1);
        assertThat(detail.episodeCount()).isEqualTo(1);

        EpisodeResponse episodeResponse = seasonService.getEpisode("titulo-de-prueba", 1, 1);

        assertThat(episodeResponse.title()).isEqualTo("Episodio 1");
        assertThat(episodeResponse.videos()).hasSize(1);
        VideoSourceResponse videoResponse = episodeResponse.videos().getFirst();
        assertThat(videoResponse.streamUrl()).isEqualTo("/api/streaming/sources/" + video.getId());
        assertThat(videoResponse.subtitles()).hasSize(1);
        assertThat(videoResponse.subtitles().getFirst().url())
                .isEqualTo("/api/streaming/subtitles/" + subtitleRepository.findAll().getFirst().getId());

        ResponseEntity<byte[]> imageResponse = imageService.serve(poster.getId());
        assertThat(imageResponse.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(imageResponse.getBody()).isEqualTo("<svg/>".getBytes(StandardCharsets.UTF_8));

        Path mediaFile = Path.of(System.getProperty("java.io.tmpdir"), "animedb-test-media",
                "videos/anime/2026/titulo-de-prueba/temporada-01/s01e01.mp4");
        Files.createDirectories(mediaFile.getParent());
        Files.writeString(mediaFile, "0123456789");

        ResponseEntity<?> rangeResponse = streamingService.stream(video.getId(), "bytes=2-5");

        assertThat(rangeResponse.getStatusCode()).isEqualTo(HttpStatus.PARTIAL_CONTENT);
        assertThat(rangeResponse.getHeaders().getFirst("Content-Range")).isEqualTo("bytes 2-5/10");
        try (InputStream input = ((org.springframework.core.io.InputStreamResource) rangeResponse.getBody())
                .getInputStream()) {
            assertThat(new String(input.readAllBytes(), StandardCharsets.UTF_8)).isEqualTo("2345");
        }
    }
}
