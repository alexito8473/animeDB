package com.animeplatform.anime_platform;

import com.animeplatform.anime_platform.config.exceptions.ConflictException;
import com.animeplatform.anime_platform.config.exceptions.UnauthorizedException;
import com.animeplatform.anime_platform.dtos.account.AccountLoginRequest;
import com.animeplatform.anime_platform.dtos.account.AccountProgressRequest;
import com.animeplatform.anime_platform.dtos.account.AccountRegisterRequest;
import com.animeplatform.anime_platform.dtos.account.AccountSessionResponse;
import com.animeplatform.anime_platform.dtos.account.MediaUserStateResponse;
import com.animeplatform.anime_platform.dtos.account.RecommendationResponse;
import com.animeplatform.anime_platform.dtos.account.WatchProgressResponse;
import com.animeplatform.anime_platform.models.Account;
import com.animeplatform.anime_platform.models.Episode;
import com.animeplatform.anime_platform.models.Genre;
import com.animeplatform.anime_platform.models.Media;
import com.animeplatform.anime_platform.models.Profile;
import com.animeplatform.anime_platform.models.Season;
import com.animeplatform.anime_platform.models.enums.EpisodeStatus;
import com.animeplatform.anime_platform.models.enums.MediaCategory;
import com.animeplatform.anime_platform.models.enums.MediaFormat;
import com.animeplatform.anime_platform.models.enums.MediaStatus;
import com.animeplatform.anime_platform.repositories.AccountRepository;
import com.animeplatform.anime_platform.repositories.EpisodeRepository;
import com.animeplatform.anime_platform.repositories.GenreRepository;
import com.animeplatform.anime_platform.repositories.MediaRepository;
import com.animeplatform.anime_platform.repositories.ProfileRepository;
import com.animeplatform.anime_platform.repositories.SeasonRepository;
import com.animeplatform.anime_platform.services.account.auth.AccountAuthService;
import com.animeplatform.anime_platform.services.account.dashboard.AccountDashboardService;
import com.animeplatform.anime_platform.services.account.library.AccountLibraryService;
import com.animeplatform.anime_platform.services.account.recommendation.AccountRecommendationService;
import com.animeplatform.anime_platform.services.account.session.AccountSessionService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.HttpHeaders;
import org.springframework.mock.web.MockCookie;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Set;
import java.util.concurrent.atomic.AtomicInteger;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

@SpringBootTest
@ActiveProfiles("test")
@Transactional
class AccountServiceTests {

    private static final String PASSWORD = "Zx9!mQ2#vL7@pR4$";
    private static final AtomicInteger IP_COUNTER = new AtomicInteger(1);

    @Autowired
    private AccountAuthService authService;

    @Autowired
    private AccountSessionService sessionService;

    @Autowired
    private AccountLibraryService libraryService;

    @Autowired
    private AccountDashboardService dashboardService;

    @Autowired
    private AccountRecommendationService recommendationService;

    @Autowired
    private AccountRepository accountRepository;

    @Autowired
    private ProfileRepository profileRepository;

    @Autowired
    private MediaRepository mediaRepository;

    @Autowired
    private SeasonRepository seasonRepository;

    @Autowired
    private EpisodeRepository episodeRepository;

    @Autowired
    private GenreRepository genreRepository;

    @Test
    void registeringCreatesAnIndependentAccountProfileAndSession() {
        Registered registered = register("nuevo@example.test");

        Account account = accountRepository.findById(registered.session().id()).orElseThrow();
        assertThat(account.getEmail()).isEqualTo("nuevo@example.test");
        assertThat(account.getAccountName()).isEqualTo("nuevo");
        assertThat(account.getPasswordHash()).isNotEqualTo(PASSWORD);

        List<Profile> profiles = profileRepository.findByAccountIdOrderByNameAsc(account.getId());
        assertThat(profiles).hasSize(1);
        assertThat(profiles.getFirst().getName()).isEqualTo("nuevo");

        assertThat(sessionService.resolve(registered.request())).contains(account);

        // La sesión pública no crea ni reutiliza el SecurityContext del panel.
        assertThat(SecurityContextHolder.getContext().getAuthentication()).isNull();
        assertThat(registered.request().getSession(false)).isNull();

        String setCookie = registered.setCookie();
        assertThat(setCookie).contains("HttpOnly");
        assertThat(setCookie).contains("SameSite=Lax");
        assertThat(setCookie).doesNotContain("Max-Age");
    }

    @Test
    void rememberMeMakesThePublicCookiePersistent() {
        MockHttpServletRequest request = newRequest();
        MockHttpServletResponse response = new MockHttpServletResponse();

        authService.register(
                new AccountRegisterRequest("recordar@example.test", PASSWORD, "Recordar", true),
                request,
                response
        );

        String setCookie = response.getHeaders(HttpHeaders.SET_COOKIE).iterator().next();
        assertThat(setCookie).contains("Max-Age=");
        assertThat(setCookie).contains("HttpOnly");
    }

    @Test
    void duplicateEmailAndWrongPasswordAreRejected() {
        register("repetido@example.test");
        MockHttpServletRequest request = newRequest();

        assertThatThrownBy(() -> authService.register(
                new AccountRegisterRequest("repetido@example.test", PASSWORD, "Otro", false),
                request,
                new MockHttpServletResponse()
        )).isInstanceOf(ConflictException.class);

        assertThatThrownBy(() -> authService.login(
                new AccountLoginRequest("repetido@example.test", "Wrong-Password-123!", false),
                request,
                new MockHttpServletResponse()
        )).isInstanceOf(UnauthorizedException.class);
    }

    @Test
    void favoritesRatingsAndEpisodeStateArePersisted() {
        Registered registered = register("biblioteca@example.test");
        Media media = createSeries("Biblioteca", "biblioteca", createGenre("Acción", "accion"));
        Episode first = createEpisode(media, 1, 1, 1440);
        Episode second = createEpisode(media, 1, 2, 1440);

        MediaUserStateResponse state = libraryService.setFavorite(
                registered.account(),
                media.getSlug(),
                true
        );
        assertThat(state.favorite()).isTrue();

        state = libraryService.setMediaRating(registered.account(), media.getSlug(), 5);
        assertThat(state.rating()).isEqualTo(5);

        state = libraryService.setEpisodeRating(registered.account(), first.getId(), 4);
        assertThat(state.episodes())
                .filteredOn(episode -> episode.episodeId().equals(first.getId()))
                .singleElement()
                .extracting(episode -> episode.rating())
                .isEqualTo(4);

        assertThat(libraryService.getState(registered.account(), media.getSlug()).favorite()).isTrue();

        state = libraryService.setFavorite(registered.account(), media.getSlug(), false);
        assertThat(state.favorite()).isFalse();

        state = libraryService.setMediaRating(registered.account(), media.getSlug(), null);
        assertThat(state.rating()).isNull();

        assertThat(dashboardService.favorites(registered.account())).isEmpty();
        assertThat(dashboardService.ratings(registered.account())).isEmpty();
    }

    @Test
    void progressCanBeResumedAndAppearsInTheDashboard() {
        Registered registered = register("progreso@example.test");
        Media media = createSeries("Progreso", "progreso", createGenre("Drama", "drama"));
        Episode episode = createEpisode(media, 1, 1, 1440);

        MediaUserStateResponse state = libraryService.updateProgress(
                registered.account(),
                new AccountProgressRequest(null, episode.getId(), 360, 1440, false)
        );

        assertThat(state.episodes()).singleElement()
                .extracting(episodeState -> episodeState.positionSeconds())
                .isEqualTo(360);

        List<WatchProgressResponse> continueWatching = dashboardService.continueWatching(
                registered.account(),
                10
        );
        assertThat(continueWatching).singleElement().satisfies(item -> {
            assertThat(item.mediaSlug()).isEqualTo("progreso");
            assertThat(item.episodeNumber()).isEqualTo(1);
            assertThat(item.positionSeconds()).isEqualTo(360);
            assertThat(item.percent()).isEqualTo(25);
            assertThat(item.completed()).isFalse();
        });

        libraryService.updateProgress(
                registered.account(),
                new AccountProgressRequest(null, episode.getId(), 1440, 1440, true)
        );

        assertThat(dashboardService.continueWatching(registered.account(), 10)).isEmpty();
        assertThat(dashboardService.history(registered.account(), 10)).singleElement()
                .extracting(WatchProgressResponse::completed)
                .isEqualTo(true);

        assertThat(dashboardService.summary(registered.account()).episodesCompleted()).isEqualTo(1);
    }

    @Test
    void markingASeasonOrTheWholeMediaMarksItsEpisodes() {
        Registered registered = register("vistos@example.test");
        Media media = createSeries("Vistos", "vistos", createGenre("Comedia", "comedia"));
        createEpisode(media, 1, 1, 1440);
        createEpisode(media, 1, 2, 1440);
        createEpisode(media, 2, 1, 1440);

        MediaUserStateResponse seasonState = libraryService.setSeasonWatched(
                registered.account(),
                media.getSlug(),
                1,
                true
        );

        assertThat(seasonState.seasons())
                .filteredOn(season -> season.seasonNumber() == 1)
                .singleElement()
                .extracting(season -> season.watched())
                .isEqualTo(true);
        assertThat(seasonState.watched()).isFalse();

        MediaUserStateResponse mediaState = libraryService.setMediaWatched(
                registered.account(),
                media.getSlug(),
                true
        );
        assertThat(mediaState.watched()).isTrue();
        assertThat(mediaState.episodes()).allMatch(episode -> episode.completed());
        assertThat(mediaState.seasons()).allMatch(season -> season.watched());
    }

    @Test
    void recommendationsUseTheGenresOfTheUserLibrary() {
        Registered registered = register("recomendaciones@example.test");
        Genre accion = createGenre("Acción", "accion");
        Genre comedia = createGenre("Comedia", "comedia");

        Media favorito = createSeries("Favorito", "favorito", accion);
        Media parecido = createSeries("Parecido", "parecido", accion);
        createSeries("Distinto", "distinto", comedia);
        createEpisode(favorito, 1, 1, 1440);

        libraryService.setFavorite(registered.account(), favorito.getSlug(), true);

        List<RecommendationResponse> recommendations = recommendationService.recommendations(
                registered.account(),
                10
        );

        assertThat(recommendations)
                .isNotEmpty()
                .noneMatch(item -> item.media().slug().equals("favorito"))
                .noneMatch(item -> item.media().slug().equals("distinto"));

        RecommendationResponse first = recommendations.getFirst();
        assertThat(first.media().slug()).isEqualTo("parecido");
        assertThat(first.matchedGenres()).contains("Acción");
        assertThat(first.reason()).contains("Acción");
    }

    private Registered register(String email) {
        MockHttpServletRequest request = newRequest();
        MockHttpServletResponse response = new MockHttpServletResponse();

        String name = email.substring(0, email.indexOf('@'));
        AccountSessionResponse session = authService.register(
                new AccountRegisterRequest(email, PASSWORD, name, false),
                request,
                response
        );

        String setCookie = response.getHeaders(HttpHeaders.SET_COOKIE).iterator().next();
        MockCookie cookie = MockCookie.parse(setCookie);
        MockHttpServletRequest authenticated = newRequest();
        authenticated.setCookies(cookie);

        return new Registered(
                session,
                authenticated,
                setCookie,
                accountRepository.findById(session.id()).orElseThrow()
        );
    }

    private MockHttpServletRequest newRequest() {
        MockHttpServletRequest request = new MockHttpServletRequest();
        int value = IP_COUNTER.getAndIncrement();
        request.setRemoteAddr("198.51.100." + ((value % 250) + 1));
        request.addHeader("User-Agent", "JUnit");
        return request;
    }

    private Genre createGenre(String name, String slug) {
        return genreRepository.findBySlug(slug).orElseGet(() -> {
            Genre genre = new Genre();
            genre.setName(name);
            genre.setSlug(slug);
            return genreRepository.save(genre);
        });
    }

    private Media createSeries(String title, String slug, Genre genre) {
        Media media = new Media();
        media.setCategory(MediaCategory.ANIME);
        media.setFormat(MediaFormat.SERIES);
        media.setTitle(title);
        media.setSlug(slug);
        media.setStatus(MediaStatus.FINISHED);
        media.setMinAge(0);
        media.setEpisodeDurationMinutes(24);
        media.setGenres(Set.of(genre));
        return mediaRepository.save(media);
    }

    private Episode createEpisode(Media media, int seasonNumber, int episodeNumber, int durationSeconds) {
        Season season = seasonRepository.findByMediaIdAndSeasonNumber(media.getId(), seasonNumber)
                .orElseGet(() -> {
                    Season value = new Season();
                    value.setMedia(media);
                    value.setSeasonNumber(seasonNumber);
                    return seasonRepository.save(value);
                });

        Episode episode = new Episode();
        episode.setSeason(season);
        episode.setEpisodeNumber(episodeNumber);
        episode.setTitle("Episodio " + episodeNumber);
        episode.setDurationSeconds(durationSeconds);
        episode.setStatus(EpisodeStatus.ACTIVE);
        return episodeRepository.save(episode);
    }

    private record Registered(
            AccountSessionResponse session,
            MockHttpServletRequest request,
            String setCookie,
            Account account
    ) {
    }
}
