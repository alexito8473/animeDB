package com.animeplatform.anime_platform;

import com.animeplatform.anime_platform.dtos.HomeResponse;
import com.animeplatform.anime_platform.dtos.LatestEpisodeResponse;
import com.animeplatform.anime_platform.dtos.UpcomingReleaseResponse;
import com.animeplatform.anime_platform.models.Episode;
import com.animeplatform.anime_platform.models.Media;
import com.animeplatform.anime_platform.models.Season;
import com.animeplatform.anime_platform.models.VideoSource;
import com.animeplatform.anime_platform.models.enums.EpisodeStatus;
import com.animeplatform.anime_platform.models.enums.MediaCategory;
import com.animeplatform.anime_platform.models.enums.MediaFormat;
import com.animeplatform.anime_platform.models.enums.MediaStatus;
import com.animeplatform.anime_platform.models.enums.UpcomingReleaseType;
import com.animeplatform.anime_platform.repositories.EpisodeRepository;
import com.animeplatform.anime_platform.repositories.MediaRepository;
import com.animeplatform.anime_platform.repositories.SeasonRepository;
import com.animeplatform.anime_platform.repositories.VideoSourceRepository;
import com.animeplatform.anime_platform.services.home.HomeService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;

import static org.assertj.core.api.Assertions.assertThat;

@SpringBootTest
@ActiveProfiles("test")
@Transactional
class HomeServiceTests {

    @Autowired
    private HomeService homeService;

    @Autowired
    private MediaRepository mediaRepository;

    @Autowired
    private SeasonRepository seasonRepository;

    @Autowired
    private EpisodeRepository episodeRepository;

    @Autowired
    private VideoSourceRepository videoSourceRepository;

    @Test
    void homeIncludesLatestContentAndUpcomingReleases() {
        Media ongoing = media("Serie de prueba", "serie-de-prueba", MediaFormat.SERIES,
                MediaStatus.ONGOING, 2026);
        ongoing = mediaRepository.save(ongoing);

        Media upcomingMedia = media("Estreno futuro", "estreno-futuro", MediaFormat.MOVIE,
                MediaStatus.UPCOMING, 2028);
        mediaRepository.save(upcomingMedia);

        Season season = new Season();
        season.setMedia(ongoing);
        season.setSeasonNumber(1);
        season.setTitle("Temporada 1");
        season.setReleaseYear(2026);
        season = seasonRepository.save(season);

        Episode playable = episode(season, 1, "Episodio disponible",
                EpisodeStatus.ACTIVE, LocalDate.now().minusDays(2));
        playable = episodeRepository.save(playable);

        VideoSource video = new VideoSource();
        video.setEpisode(playable);
        video.setUrl("/media/videos/episodio-1.mp4");
        videoSourceRepository.save(video);

        episodeRepository.save(episode(season, 2, "Episodio sin vídeo",
                EpisodeStatus.ACTIVE, LocalDate.now().minusDays(1)));

        Episode upcomingEpisode = episode(season, 3, "Próximo episodio",
                EpisodeStatus.UPCOMING, LocalDate.now().plusDays(7));
        episodeRepository.save(upcomingEpisode);

        HomeResponse home = homeService.home(12);

        assertThat(home.recent())
                .extracting("slug")
                .contains("serie-de-prueba", "estreno-futuro");
        assertThat(home.latestSeasons())
                .anySatisfy(seasonDto -> {
                    assertThat(seasonDto.mediaSlug()).isEqualTo("serie-de-prueba");
                    assertThat(seasonDto.seasonNumber()).isEqualTo(1);
                    assertThat(seasonDto.episodeCount()).isEqualTo(3);
                });
        assertThat(home.latestEpisodes())
                .extracting(LatestEpisodeResponse::title)
                .contains("Episodio disponible")
                .doesNotContain("Episodio sin vídeo", "Próximo episodio");
        assertThat(home.latestEpisodes())
                .filteredOn(item -> "Episodio disponible".equals(item.title()))
                .singleElement()
                .satisfies(item -> {
                    assertThat(item.seasonNumber()).isEqualTo(1);
                    assertThat(item.episodeNumber()).isEqualTo(1);
                    assertThat(item.videoCount()).isEqualTo(1);
                });
        assertThat(home.upcoming())
                .extracting(UpcomingReleaseResponse::type)
                .contains(UpcomingReleaseType.EPISODE, UpcomingReleaseType.MEDIA);
        assertThat(home.upcoming())
                .filteredOn(item -> item.type() == UpcomingReleaseType.EPISODE)
                .anySatisfy(item -> {
                    assertThat(item.mediaSlug()).isEqualTo("serie-de-prueba");
                    assertThat(item.episodeNumber()).isEqualTo(3);
                    assertThat(item.airDate()).isAfterOrEqualTo(LocalDate.now());
                });
        assertThat(home.upcoming())
                .filteredOn(item -> item.type() == UpcomingReleaseType.MEDIA)
                .anySatisfy(item -> assertThat(item.mediaSlug()).isEqualTo("estreno-futuro"));
        assertThat(home.stats().total()).isGreaterThanOrEqualTo(2);
        assertThat(home.stats().anime()).isGreaterThanOrEqualTo(1);
        assertThat(home.stats().movies()).isGreaterThanOrEqualTo(1);
    }

    @Test
    void homeRespectsLimitAndClampsInvalidValues() {
        for (int index = 0; index < 3; index++) {
            mediaRepository.save(media("Título " + index, "titulo-" + index,
                    MediaFormat.SERIES, MediaStatus.ONGOING, 2026));
        }

        HomeResponse limited = homeService.home(1);
        assertThat(limited.recent()).hasSize(1);
        assertThat(limited.latestSeasons()).hasSizeLessThanOrEqualTo(1);
        assertThat(limited.latestEpisodes()).hasSizeLessThanOrEqualTo(1);
        assertThat(limited.upcoming()).hasSizeLessThanOrEqualTo(1);

        HomeResponse atLeastOne = homeService.home(0);
        assertThat(atLeastOne.recent()).hasSize(1);
    }

    private Media media(String title, String slug, MediaFormat format,
                        MediaStatus status, Integer releaseYear) {
        Media media = new Media();
        media.setTitle(title);
        media.setSlug(slug);
        media.setCategory(MediaCategory.ANIME);
        media.setFormat(format);
        media.setStatus(status);
        media.setReleaseYear(releaseYear);
        media.setMinAge(0);
        return media;
    }

    private Episode episode(Season season, int number, String title,
                            EpisodeStatus status, LocalDate airDate) {
        Episode episode = new Episode();
        episode.setSeason(season);
        episode.setEpisodeNumber(number);
        episode.setTitle(title);
        episode.setStatus(status);
        episode.setAirDate(airDate);
        return episode;
    }
}
