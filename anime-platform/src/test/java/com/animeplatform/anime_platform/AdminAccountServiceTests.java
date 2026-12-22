package com.animeplatform.anime_platform;

import com.animeplatform.anime_platform.config.exceptions.BadRequestException;
import com.animeplatform.anime_platform.config.exceptions.ConflictException;
import com.animeplatform.anime_platform.config.exceptions.ForbiddenException;
import com.animeplatform.anime_platform.config.exceptions.ResourceNotFoundException;
import com.animeplatform.anime_platform.config.exceptions.UnauthorizedException;
import com.animeplatform.anime_platform.dtos.account.AccountChangePasswordRequest;
import com.animeplatform.anime_platform.dtos.account.AccountLoginRequest;
import com.animeplatform.anime_platform.dtos.account.AccountProgressRequest;
import com.animeplatform.anime_platform.dtos.account.AccountRegisterRequest;
import com.animeplatform.anime_platform.dtos.account.AccountSessionResponse;
import com.animeplatform.anime_platform.dtos.admin.AdminAccountForcePasswordChangeRequest;
import com.animeplatform.anime_platform.dtos.admin.AdminAccountPasswordResetRequest;
import com.animeplatform.anime_platform.dtos.admin.AdminAccountPasswordResetResponse;
import com.animeplatform.anime_platform.dtos.admin.AdminAccountResponse;
import com.animeplatform.anime_platform.dtos.admin.AdminAccountUpdateRequest;
import com.animeplatform.anime_platform.dtos.admin.AdminProfileUpdateRequest;
import com.animeplatform.anime_platform.models.Account;
import com.animeplatform.anime_platform.models.AdminUser;
import com.animeplatform.anime_platform.models.Episode;
import com.animeplatform.anime_platform.models.Genre;
import com.animeplatform.anime_platform.models.Media;
import com.animeplatform.anime_platform.models.Profile;
import com.animeplatform.anime_platform.models.Season;
import com.animeplatform.anime_platform.models.enums.AccountStatus;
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
import com.animeplatform.anime_platform.services.account.library.AccountLibraryService;
import com.animeplatform.anime_platform.services.account.session.AccountSessionService;
import com.animeplatform.anime_platform.services.admin.account.AdminAccountService;
import com.animeplatform.anime_platform.utils.constants.AuditActions;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpHeaders;
import org.springframework.mock.web.MockCookie;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Set;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

@Transactional
class AdminAccountServiceTests extends AdminTestSupport {

    private static final String ACCOUNT_PASSWORD = "Zx9!mQ2#vL7@pR4$";
    private static final String MANUAL_PASSWORD = "Manual#Pass1234";

    @Autowired
    private AdminAccountService accountService;

    @Autowired
    private AccountAuthService accountAuthService;

    @Autowired
    private AccountSessionService accountSessionService;

    @Autowired
    private AccountLibraryService libraryService;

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
    void listsSearchesAndFiltersAccounts() {
        authenticateAs(createAdmin("super1", "SUPER_ADMIN", true, false));
        Registered first = registerAccount("ana@example.test", "Ana Uno");
        Registered second = registerAccount("bruno@example.test", "Bruno Dos");
        registerAccount("carla@example.test", "Carla Tres");

        accountService.suspend(second.account().getId());

        var all = accountService.list(
                null,
                null,
                PageRequest.of(0, 20, Sort.by(Sort.Direction.DESC, "createdAt"))
        );
        assertThat(all.getTotalElements()).isEqualTo(3);

        var searchByEmail = accountService.list(
                "ANA@",
                null,
                PageRequest.of(0, 20)
        );
        assertThat(searchByEmail.getContent())
                .extracting(item -> item.email())
                .containsExactly("ana@example.test");

        var searchByName = accountService.list(
                "bruno",
                null,
                PageRequest.of(0, 20)
        );
        assertThat(searchByName.getContent())
                .extracting(item -> item.id())
                .containsExactly(second.account().getId());

        var suspended = accountService.list(
                null,
                AccountStatus.SUSPENDED,
                PageRequest.of(0, 20)
        );
        assertThat(suspended.getContent())
                .extracting(item -> item.id())
                .containsExactly(second.account().getId());
        assertThat(suspended.getContent().getFirst().mustChangePassword()).isFalse();
        assertThat(accountService.get(first.account().getId()).profiles()).hasSize(1);
    }

    @Test
    void updatesAccountAndAllProfilesWithValidation() {
        authenticateAs(createAdmin("super2", "SUPER_ADMIN", true, false));
        Registered target = registerAccount("editado@example.test", "Nombre Viejo");
        registerAccount("ocupado@example.test", "Ocupado");

        AdminAccountResponse updated = accountService.update(
                target.account().getId(),
                new AdminAccountUpdateRequest(
                        "Nuevo@Example.Test",
                        "Nombre Nuevo",
                        true,
                        List.of(
                                new AdminProfileUpdateRequest(
                                        target.profile().getId(),
                                        "Principal",
                                        true,
                                        13,
                                        "en"
                                ),
                                new AdminProfileUpdateRequest(
                                        null,
                                        "Infantil",
                                        true,
                                        7,
                                        "es"
                                )
                        )
                )
        );

        assertThat(updated.email()).isEqualTo("nuevo@example.test");
        assertThat(updated.accountName()).isEqualTo("Nombre Nuevo");
        assertThat(updated.emailVerified()).isTrue();
        assertThat(updated.emailVerifiedAt()).isNotNull();
        assertThat(updated.profiles()).hasSize(2);
        assertThat(updated.profiles())
                .anySatisfy(profile -> {
                    assertThat(profile.name()).isEqualTo("Principal");
                    assertThat(profile.kids()).isTrue();
                    assertThat(profile.maxAge()).isEqualTo(13);
                    assertThat(profile.language()).isEqualTo("en");
                })
                .anySatisfy(profile -> {
                    assertThat(profile.name()).isEqualTo("Infantil");
                    assertThat(profile.kids()).isTrue();
                    assertThat(profile.maxAge()).isEqualTo(7);
                });
        assertThat(auditCount(AuditActions.ACCOUNT_UPDATED)).isEqualTo(1);

        assertThatThrownBy(() -> accountService.update(
                target.account().getId(),
                new AdminAccountUpdateRequest("ocupado@example.test", null, null, null)
        )).isInstanceOf(ConflictException.class);

        assertThatThrownBy(() -> accountService.update(
                target.account().getId(),
                new AdminAccountUpdateRequest(
                        null,
                        null,
                        null,
                        List.of(
                                new AdminProfileUpdateRequest(
                                        target.profile().getId(),
                                        "Infantil",
                                        false,
                                        null,
                                        "es"
                                )
                        )
                )
        )).isInstanceOf(ConflictException.class);

        assertThatThrownBy(() -> accountService.update(
                target.account().getId(),
                new AdminAccountUpdateRequest(
                        null,
                        null,
                        null,
                        List.of(new AdminProfileUpdateRequest(
                                target.profile().getId(),
                                "Principal",
                                false,
                                12,
                                "es"
                        ))
                )
        )).isInstanceOf(BadRequestException.class);

        assertThatThrownBy(() -> accountService.update(
                target.account().getId(),
                new AdminAccountUpdateRequest(
                        null,
                        null,
                        null,
                        List.of(
                                new AdminProfileUpdateRequest(
                                        target.profile().getId(),
                                        "Principal",
                                        false,
                                        null,
                                        "es"
                                ),
                                new AdminProfileUpdateRequest(
                                        null,
                                        "PRINCIPAL",
                                        false,
                                        null,
                                        "es"
                                )
                        )
                )
        )).isInstanceOf(ConflictException.class);

        assertThatThrownBy(() -> accountService.update(
                target.account().getId(),
                new AdminAccountUpdateRequest(null, null, null, List.of())
        )).isInstanceOf(BadRequestException.class);

        // Quitar la verificación vuelve a dejar la fecha a null.
        AdminAccountResponse unverified = accountService.update(
                target.account().getId(),
                new AdminAccountUpdateRequest(null, null, false, null)
        );
        assertThat(unverified.emailVerified()).isFalse();
        assertThat(unverified.emailVerifiedAt()).isNull();
    }

    @Test
    void suspendsReactivatesAndSoftDeletesWhilePreservingHistory() {
        authenticateAs(createAdmin("super3", "SUPER_ADMIN", true, false));
        Registered target = registerAccount("historial@example.test", "Historial");
        Media media = createSeries("Historial", "historial", createGenre("Drama", "drama"));
        Episode episode = createEpisode(media, 1, 1, 1440);
        libraryService.setFavorite(target.account(), media.getSlug(), true);
        libraryService.updateProgress(
                target.account(),
                new AccountProgressRequest(null, episode.getId(), 300, 1440, false)
        );

        AdminAccountResponse suspended = accountService.suspend(target.account().getId());
        assertThat(suspended.status()).isEqualTo(AccountStatus.SUSPENDED);
        assertThat(accountSessionService.resolve(target.request())).isEmpty();
        assertThat(auditCount(AuditActions.ACCOUNT_SUSPENDED)).isEqualTo(1);

        AdminAccountResponse reactivated = accountService.reactivate(target.account().getId());
        assertThat(reactivated.status()).isEqualTo(AccountStatus.ACTIVE);
        assertThat(auditCount(AuditActions.ACCOUNT_REACTIVATED)).isEqualTo(1);

        // La sesión anterior sigue invalidada tras reactivar: hay que iniciar sesión de nuevo.
        assertThat(accountSessionService.resolve(target.request())).isEmpty();

        AdminAccountResponse deleted = accountService.delete(target.account().getId());
        assertThat(deleted.status()).isEqualTo(AccountStatus.DELETED);
        assertThat(auditCount(AuditActions.ACCOUNT_DELETED)).isEqualTo(1);

        Account stored = accountRepository.findById(target.account().getId()).orElseThrow();
        assertThat(stored.getStatus()).isEqualTo(AccountStatus.DELETED);
        assertThat(profileRepository.findByAccountIdOrderByNameAsc(stored.getId())).hasSize(1);
        assertThat(accountService.favorites(stored.getId())).hasSize(1);
        assertThat(accountService.history(stored.getId(), 10)).hasSize(1);

        assertThatThrownBy(() -> accountService.suspend(stored.getId()))
                .isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> accountService.resetPassword(
                stored.getId(),
                new AdminAccountPasswordResetRequest("GENERATED", null, true)
        )).isInstanceOf(BadRequestException.class);

        AdminAccountResponse restored = accountService.reactivate(stored.getId());
        assertThat(restored.status()).isEqualTo(AccountStatus.ACTIVE);
        assertThat(auditCount(AuditActions.ACCOUNT_REACTIVATED)).isEqualTo(2);
    }

    @Test
    void resetsPasswordInGeneratedAndManualModes() {
        authenticateAs(createAdmin("super4", "SUPER_ADMIN", true, false));
        Registered target = registerAccount("reset@example.test", "Reset");

        AdminAccountPasswordResetResponse generated = accountService.resetPassword(
                target.account().getId(),
                new AdminAccountPasswordResetRequest(null, null, true)
        );
        assertThat(generated.mode()).isEqualTo("GENERATED");
        assertThat(generated.password()).hasSize(20);
        assertThat(generated.account().mustChangePassword()).isTrue();
        assertThat(generated.account().passwordChangedAt()).isNotNull();
        assertThat(passwordService.matches(
                generated.password(),
                accountRepository.findById(target.account().getId()).orElseThrow().getPasswordHash()
        )).isTrue();
        assertThat(accountSessionService.resolve(target.request())).isEmpty();
        assertThat(auditCount(AuditActions.ACCOUNT_PASSWORD_RESET)).isEqualTo(1);

        String auditDetails = jdbcTemplate.queryForObject(
                "select details from admin_audit_log where action = ?",
                String.class,
                AuditActions.ACCOUNT_PASSWORD_RESET
        );
        assertThat(auditDetails).doesNotContain(generated.password());
        assertThat(auditDetails).contains("\"mode\":\"GENERATED\"");

        assertThatThrownBy(() -> accountAuthService.login(
                new AccountLoginRequest("reset@example.test", ACCOUNT_PASSWORD, false),
                request(),
                new MockHttpServletResponse()
        )).isInstanceOf(UnauthorizedException.class);

        MockHttpServletResponse loginResponse = new MockHttpServletResponse();
        AccountSessionResponse session = accountAuthService.login(
                new AccountLoginRequest("reset@example.test", generated.password(), false),
                request(),
                loginResponse
        );
        assertThat(session.mustChangePassword()).isTrue();

        AdminAccountPasswordResetResponse manual = accountService.resetPassword(
                target.account().getId(),
                new AdminAccountPasswordResetRequest("MANUAL", MANUAL_PASSWORD, false)
        );
        assertThat(manual.mode()).isEqualTo("MANUAL");
        assertThat(manual.password()).isNull();
        assertThat(manual.account().mustChangePassword()).isFalse();
        assertThat(auditCount(AuditActions.ACCOUNT_PASSWORD_RESET)).isEqualTo(2);

        assertThat(accountAuthService.login(
                new AccountLoginRequest("reset@example.test", MANUAL_PASSWORD, false),
                request(),
                new MockHttpServletResponse()
        ).mustChangePassword()).isFalse();

        assertThatThrownBy(() -> accountService.resetPassword(
                target.account().getId(),
                new AdminAccountPasswordResetRequest("MANUAL", "corta", true)
        )).isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> accountService.resetPassword(
                target.account().getId(),
                new AdminAccountPasswordResetRequest("OTRO", null, true)
        )).isInstanceOf(BadRequestException.class);
    }

    @Test
    void forcedPasswordChangeBlocksLibraryUntilTheUserChangesIt() {
        authenticateAs(createAdmin("super5", "SUPER_ADMIN", true, false));
        Registered target = registerAccount("forzado@example.test", "Forzado");

        AdminAccountResponse forced = accountService.forcePasswordChange(
                target.account().getId(),
                new AdminAccountForcePasswordChangeRequest(true)
        );
        assertThat(forced.mustChangePassword()).isTrue();
        assertThat(auditCount(AuditActions.ACCOUNT_FORCE_PASSWORD_CHANGE)).isEqualTo(1);

        assertThatThrownBy(() -> accountSessionService.requireAccount(target.request()))
                .isInstanceOf(ForbiddenException.class);
        assertThat(accountSessionService.requireAccountAllowingPasswordChange(target.request()))
                .extracting(Account::getId)
                .isEqualTo(target.account().getId());
        assertThat(accountAuthService.me(target.request()).mustChangePassword()).isTrue();

        assertThatThrownBy(() -> accountAuthService.changePassword(
                new AccountChangePasswordRequest("Incorrecta#12345", NEW_PASSWORD),
                target.request(),
                new MockHttpServletResponse()
        )).isInstanceOf(BadRequestException.class);

        MockHttpServletResponse changeResponse = new MockHttpServletResponse();
        AccountSessionResponse changed = accountAuthService.changePassword(
                new AccountChangePasswordRequest(ACCOUNT_PASSWORD, NEW_PASSWORD),
                target.request(),
                changeResponse
        );
        assertThat(changed.mustChangePassword()).isFalse();
        assertThat(accountSessionService.resolve(target.request())).isEmpty();

        String setCookie = changeResponse.getHeaders(HttpHeaders.SET_COOKIE).iterator().next();
        MockCookie refreshedCookie = MockCookie.parse(setCookie);
        MockHttpServletRequest refreshedRequest = request();
        refreshedRequest.setCookies(refreshedCookie);
        assertThat(accountSessionService.resolve(refreshedRequest))
                .map(Account::getId)
                .contains(target.account().getId());
        assertThat(accountSessionService.requireAccount(refreshedRequest).getId())
                .isEqualTo(target.account().getId());

        assertThatThrownBy(() -> accountAuthService.login(
                new AccountLoginRequest("forzado@example.test", ACCOUNT_PASSWORD, false),
                request(),
                new MockHttpServletResponse()
        )).isInstanceOf(UnauthorizedException.class);
        assertThat(accountAuthService.login(
                new AccountLoginRequest("forzado@example.test", NEW_PASSWORD, false),
                request(),
                new MockHttpServletResponse()
        ).mustChangePassword()).isFalse();

        AdminAccountResponse forcedAgain = accountService.forcePasswordChange(
                target.account().getId(),
                new AdminAccountForcePasswordChangeRequest(true)
        );
        assertThat(forcedAgain.mustChangePassword()).isTrue();
        AdminAccountResponse disabled = accountService.forcePasswordChange(
                target.account().getId(),
                new AdminAccountForcePasswordChangeRequest(false)
        );
        assertThat(disabled.mustChangePassword()).isFalse();
        assertThat(auditCount(AuditActions.ACCOUNT_FORCE_PASSWORD_CHANGE)).isEqualTo(3);
    }

    @Test
    void revokingSessionsInvalidatesEveryActiveSession() {
        authenticateAs(createAdmin("super6", "SUPER_ADMIN", true, false));
        Registered first = registerAccount("sesiones@example.test", "Sesiones");

        MockHttpServletResponse secondLoginResponse = new MockHttpServletResponse();
        accountAuthService.login(
                new AccountLoginRequest("sesiones@example.test", ACCOUNT_PASSWORD, true),
                request(),
                secondLoginResponse
        );
        MockHttpServletRequest secondRequest = request();
        secondRequest.setCookies(MockCookie.parse(
                secondLoginResponse.getHeaders(HttpHeaders.SET_COOKIE).iterator().next()
        ));

        assertThat(accountSessionService.resolve(first.request())).isPresent();
        assertThat(accountSessionService.resolve(secondRequest)).isPresent();

        accountService.revokeSessions(first.account().getId());

        assertThat(accountSessionService.resolve(first.request())).isEmpty();
        assertThat(accountSessionService.resolve(secondRequest)).isEmpty();
        assertThat(auditCount(AuditActions.ACCOUNT_SESSIONS_REVOKED)).isEqualTo(1);
    }

    @Test
    void returnsTheDashboardInformationOfAnyAccount() {
        authenticateAs(createAdmin("super7", "SUPER_ADMIN", true, false));
        Registered target = registerAccount("panel@example.test", "Panel");
        Media media = createSeries("Panel", "panel", createGenre("Acción", "accion"));
        Episode episode = createEpisode(media, 1, 1, 1440);
        libraryService.setFavorite(target.account(), media.getSlug(), true);
        libraryService.setMediaRating(target.account(), media.getSlug(), 5);
        libraryService.updateProgress(
                target.account(),
                new AccountProgressRequest(null, episode.getId(), 1440, 1440, true)
        );

        Long id = target.account().getId();
        assertThat(accountService.summary(id).favorites()).isEqualTo(1);
        assertThat(accountService.summary(id).mediaRatings()).isEqualTo(1);
        assertThat(accountService.summary(id).episodesCompleted()).isEqualTo(1);
        assertThat(accountService.favorites(id))
                .extracting(item -> item.slug())
                .containsExactly("panel");
        assertThat(accountService.ratings(id)).hasSize(1);
        assertThat(accountService.history(id, 10)).hasSize(1);
        assertThat(accountService.continueWatching(id, 10)).isEmpty();

        assertThatThrownBy(() -> accountService.get(999_999L))
                .isInstanceOf(ResourceNotFoundException.class);
    }

    private Registered registerAccount(String email, String displayName) {
        MockHttpServletRequest request = request();
        MockHttpServletResponse response = new MockHttpServletResponse();
        AccountSessionResponse session = accountAuthService.register(
                new AccountRegisterRequest(email, ACCOUNT_PASSWORD, displayName, false),
                request,
                response
        );
        String setCookie = response.getHeaders(HttpHeaders.SET_COOKIE).iterator().next();
        MockHttpServletRequest authenticated = request();
        authenticated.setCookies(MockCookie.parse(setCookie));
        Account account = accountRepository.findById(session.id()).orElseThrow();
        Profile profile = profileRepository.findByAccountIdOrderByNameAsc(account.getId()).getFirst();
        return new Registered(session, authenticated, account, profile);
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
            Account account,
            Profile profile
    ) {
    }
}
