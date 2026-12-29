import { isPlatformBrowser } from '@angular/common';
import {
  afterNextRender,
  ChangeDetectionStrategy,
  Component,
  DestroyRef,
  ElementRef,
  inject,
  OnInit,
  PLATFORM_ID,
  signal,
  viewChild,
} from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, ParamMap, Router, RouterLink } from '@angular/router';
import {
  catchError,
  combineLatest,
  distinctUntilChanged,
  EMPTY,
  map,
  merge,
  of,
  Subject,
  switchMap,
  tap,
} from 'rxjs';

import { Episode, EpisodeSummary } from '../../../models/episode.model';
import { MediaUserState } from '../../../models/account.model';
import { MediaDetail, PageResponse } from '../../../models/media.model';
import { Season } from '../../../models/season.model';
import { Subtitle, VideoSource } from '../../../models/video.model';
import { AccountService } from '../../../services/account.service';
import { ApiService } from '../../../services/api.service';
import { MediaService } from '../../../services/media.service';
import { SeasonService } from '../../../services/season.service';
import { SeoService } from '../../../services/seo.service';
import {
  episodeDurationLabel,
  episodeStatusLabel,
} from '../../../utils/media-labels';

const PAGE_SIZE = 24;
const EPISODE_VIEW_KEY = 'animedb.episode-view';
const PROGRESS_SAVE_INTERVAL_MS = 12_000;

type EpisodeView = 'grid' | 'list';

interface SeasonRouteState {
  slug: string;
  seasonNumber: number;
}

interface EpisodeQueryState extends SeasonRouteState {
  q: string;
  page: number;
}

@Component({
  imports: [FormsModule, RouterLink],
  selector: 'app-season',
  styleUrl: './season.page.scss',
  templateUrl: './season.page.html',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class SeasonPage implements OnInit {
  private readonly route = inject(ActivatedRoute);
  private readonly router = inject(Router);
  private readonly mediaService = inject(MediaService);
  private readonly seasonService = inject(SeasonService);
  private readonly account = inject(AccountService);
  private readonly api = inject(ApiService);
  private readonly seo = inject(SeoService);
  private readonly platformId = inject(PLATFORM_ID);
  private readonly destroyRef = inject(DestroyRef);

  private readonly reloadMedia$ = new Subject<void>();
  private readonly episodesReload$ = new Subject<void>();
  private readonly episodeRequest$ = new Subject<number | null>();
  private readonly userStateRequest$ = new Subject<string | null>();
  private readonly playerRef = viewChild<ElementRef<HTMLVideoElement>>('player');

  private pendingEpisodeNumber: number | null = null;
  private resumeAt = 0;
  private lastSavedAt = 0;
  private lastSavedPosition = -1;
  private resumeAppliedForKey = '';
  private userStateResolved = false;
  private playerElement: HTMLVideoElement | null = null;

  slug = '';
  seasonNumber = 1;

  readonly media = signal<MediaDetail | null>(null);
  readonly season = signal<Season | null>(null);
  readonly episodePage = signal<PageResponse<EpisodeSummary> | null>(null);

  readonly session = this.account.session;
  readonly userState = signal<MediaUserState | null>(null);
  readonly stateBusy = signal(false);
  readonly stars = [1, 2, 3, 4, 5];

  readonly search = signal('');
  readonly page = signal(0);

  readonly loadingMedia = signal(true);
  readonly loadingEpisodes = signal(true);
  readonly mediaError = signal(false);
  readonly episodesError = signal(false);

  readonly selectedNumber = signal<number | null>(null);
  readonly selectedEpisode = signal<Episode | null>(null);
  readonly selectedVideo = signal<VideoSource | null>(null);
  readonly loadingEpisode = signal(false);
  readonly episodeError = signal(false);

  readonly viewMode = signal<EpisodeView>('grid');

  readonly episodeStatusLabel = episodeStatusLabel;
  readonly episodeDurationLabel = episodeDurationLabel;
  readonly PAGE_SIZE = PAGE_SIZE;

  constructor() {
    afterNextRender(() => {
      try {
        const saved = localStorage.getItem(EPISODE_VIEW_KEY);
        if (saved === 'grid' || saved === 'list') {
          this.viewMode.set(saved);
        }
      } catch {
        // localStorage puede estar deshabilitado; se mantiene la vista por defecto.
      }
    });
  }

  ngOnInit(): void {
    // Al desmontar la temporada se corta la descarga de vídeo en curso y se
    // guarda una última instantánea del progreso del episodio.
    this.destroyRef.onDestroy(() => this.stopPlayer());

    // Estas suscripciones se registran antes de cargar el catálogo para no
    // perder peticiones síncronas (caché o respuestas inmediatas) de episodio
    // o de estado de cuenta disparadas al resolver la ruta.
    this.episodeRequest$
      .pipe(
        switchMap((episodeNumber) => {
          if (episodeNumber == null) {
            return EMPTY;
          }
          const slug = this.slug;
          const seasonNumber = this.seasonNumber;
          return this.seasonService
            .getEpisode(slug, seasonNumber, episodeNumber)
            .pipe(
              map((episode) => ({
                slug,
                seasonNumber,
                episode,
                failed: false as const,
              })),
              catchError((err) => {
                console.error('Error al cargar el episodio:', err);
                return of({
                  slug,
                  seasonNumber,
                  episode: null,
                  failed: true as const,
                });
              }),
            );
        }),
        takeUntilDestroyed(this.destroyRef),
      )
      .subscribe(({ slug, seasonNumber, episode, failed }) => {
        if (slug !== this.slug || seasonNumber !== this.seasonNumber) {
          return;
        }
        if (failed || !episode) {
          this.episodeError.set(true);
          this.loadingEpisode.set(false);
          return;
        }
        this.selectedEpisode.set(episode);
        this.selectedVideo.set(this.primaryVideo(episode.videos));
        this.loadingEpisode.set(false);
      });

    this.userStateRequest$
      .pipe(
        switchMap((slug) => {
          if (!slug) {
            return of({ slug: null, state: null });
          }
          return this.account.ensureSession().pipe(
            switchMap((session) => {
              if (!session) {
                return of(null);
              }
              return this.account.getMediaState(slug).pipe(catchError(() => of(null)));
            }),
            map((state) => ({ slug, state })),
            catchError(() => of({ slug, state: null })),
          );
        }),
        takeUntilDestroyed(this.destroyRef),
      )
      .subscribe(({ slug, state }) => {
        if (slug !== this.slug) {
          return;
        }
        this.userState.set(state);
        this.userStateResolved = true;
        this.tryResumeCurrentVideo();
      });

    const routeParams$ = this.route.paramMap.pipe(
      map((params) => this.parseRouteState(params)),
      distinctUntilChanged(
        (previous, current) =>
          previous.slug === current.slug &&
          previous.seasonNumber === current.seasonNumber,
      ),
    );

    merge(
      routeParams$,
      this.reloadMedia$.pipe(map(() => this.parseRouteState(this.route.snapshot.paramMap))),
    )
      .pipe(
        switchMap((state) => {
          this.prepareSeason(state);

          if (!state.slug) {
            this.mediaError.set(true);
            this.loadingMedia.set(false);
            return EMPTY;
          }

          this.loadingMedia.set(true);
          this.mediaError.set(false);

          return this.mediaService.getBySlug(state.slug).pipe(
            map((media) => ({ state, media, failed: false as const })),
            catchError((err) => {
              console.error('Error al cargar el título:', err);
              return of({ state, media: null, failed: true as const });
            }),
          );
        }),
        takeUntilDestroyed(this.destroyRef),
      )
      .subscribe(({ state, media, failed }) => {
        if (failed || !media) {
          this.mediaError.set(true);
          this.loadingMedia.set(false);
          return;
        }

        this.media.set(media);
        const season =
          media.seasons.find((item) => item.seasonNumber === state.seasonNumber) ?? null;
        this.season.set(season);
        this.loadingMedia.set(false);
        this.updateSeo(media, season, state);

        if (isPlatformBrowser(this.platformId)) {
          this.userStateRequest$.next(media.slug);
        } else {
          this.userStateResolved = true;
        }

        if (this.pendingEpisodeNumber != null) {
          const episodeNumber = this.pendingEpisodeNumber;
          const pendingResume = this.resumeAt;
          this.pendingEpisodeNumber = null;
          this.openEpisode(episodeNumber, { resumeAt: pendingResume, syncUrl: false });
        }
      });

    const routeEpisodes$ = combineLatest([
      this.route.paramMap,
      this.route.queryParamMap,
    ]).pipe(
      map(([params, query]) => this.parseEpisodeQuery(params, query)),
      distinctUntilChanged(
        (previous, current) =>
          previous.slug === current.slug &&
          previous.seasonNumber === current.seasonNumber &&
          previous.q === current.q &&
          previous.page === current.page,
      ),
    );

    merge(
      routeEpisodes$,
      this.episodesReload$.pipe(map(() => this.currentEpisodeQuery())),
    )
      .pipe(
        tap((query) => {
          this.search.set(query.q);
          this.page.set(query.page);
        }),
        switchMap((query) => {
          this.loadingEpisodes.set(true);
          this.episodesError.set(false);

          if (!query.slug) {
            return of({ query, response: null, failed: false as const, skipped: true as const });
          }

          return this.seasonService
            .getEpisodePage(
              query.slug,
              query.seasonNumber,
              query.page,
              PAGE_SIZE,
              query.q,
            )
            .pipe(
              map((response) => ({
                query,
                response,
                failed: false as const,
                skipped: false as const,
              })),
              catchError((err) => {
                console.error('Error al cargar los episodios:', err);
                return of({
                  query,
                  response: null,
                  failed: true as const,
                  skipped: false as const,
                });
              }),
            );
        }),
        takeUntilDestroyed(this.destroyRef),
      )
      .subscribe(({ query, response, failed, skipped }) => {
        if (query.slug !== this.slug || query.seasonNumber !== this.seasonNumber) {
          return;
        }
        if (skipped) {
          this.episodePage.set(null);
          this.loadingEpisodes.set(false);
          return;
        }
        if (failed || !response) {
          this.episodePage.set(null);
          this.episodesError.set(true);
          this.loadingEpisodes.set(false);
          return;
        }
        this.episodePage.set(response);
        this.page.set(response.number);
        this.loadingEpisodes.set(false);
      });

    // Mantiene sincronizado el episodio activo con la URL (?episode= y ?t=)
    // aunque solo cambien los parámetros de consulta sobre la misma temporada.
    combineLatest([this.route.paramMap, this.route.queryParamMap])
      .pipe(
        map(([params, query]) => ({
          ...this.parseRouteState(params),
          episodeNumber: this.parsePositiveInt(query.get('episode')),
          resumeAt: this.parseResumeSeconds(query.get('t')),
        })),
        distinctUntilChanged(
          (previous, current) =>
            previous.slug === current.slug &&
            previous.seasonNumber === current.seasonNumber &&
            previous.episodeNumber === current.episodeNumber &&
            previous.resumeAt === current.resumeAt,
        ),
        takeUntilDestroyed(this.destroyRef),
      )
      .subscribe(({ slug, seasonNumber, episodeNumber, resumeAt }) => {
        if (
          slug !== this.slug ||
          seasonNumber !== this.seasonNumber ||
          this.loadingMedia()
        ) {
          return;
        }

        if (episodeNumber == null) {
          if (this.selectedNumber() != null) {
            this.stopPlayer();
            this.selectedNumber.set(null);
            this.selectedEpisode.set(null);
            this.selectedVideo.set(null);
            this.resumeAt = 0;
            this.loadingEpisode.set(false);
            this.episodeError.set(false);
          }
          return;
        }

        if (this.selectedNumber() === episodeNumber) {
          return;
        }

        this.openEpisode(episodeNumber, { resumeAt, syncUrl: false });
      });
  }

  loadMedia(): void {
    this.reloadMedia$.next();
  }

  loadEpisodes(): void {
    this.episodesReload$.next();
  }

  applySearch(): void {
    this.navigate(0);
  }

  changePage(page: number): void {
    const current = this.episodePage();
    if (!current || page < 0 || page >= current.totalPages) {
      return;
    }
    this.navigate(page);
  }

  clearSearch(): void {
    this.search.set('');
    this.navigate(0);
  }

  selectEpisode(summary: EpisodeSummary): void {
    this.openEpisode(summary.episodeNumber);
  }

  selectVideo(video: VideoSource): void {
    if (this.selectedVideo()?.id === video.id) {
      return;
    }
    const videoElement = this.currentPlayer();
    if (videoElement) {
      const position = videoElement.currentTime;
      if (Number.isFinite(position) && position >= 5) {
        this.resumeAt = Math.floor(position);
      }
    }
    this.stopPlayer();
    this.selectedVideo.set(video);
    this.resumeAppliedForKey = '';
    this.lastSavedAt = 0;
    this.lastSavedPosition = -1;
  }

  setViewMode(mode: EpisodeView): void {
    this.viewMode.set(mode);
    try {
      localStorage.setItem(EPISODE_VIEW_KEY, mode);
    } catch {
      // Si no se puede persistir, la vista sigue funcionando en esta sesión.
    }
  }

  previousEpisode(): void {
    const previous = this.neighbour(-1);
    if (previous) {
      this.selectEpisode(previous);
    }
  }

  nextEpisode(): void {
    const next = this.neighbour(1);
    if (next) {
      this.selectEpisode(next);
    }
  }

  hasPrevious(): boolean {
    return this.neighbour(-1) !== null;
  }

  hasNext(): boolean {
    return this.neighbour(1) !== null;
  }

  posterUrl(): string | undefined {
    return this.api.resolve(this.season()?.posterUrl ?? this.media()?.posterUrl);
  }

  backdropUrl(): string | undefined {
    return this.api.resolve(
      this.season()?.backdropUrl ?? this.media()?.backdropUrl,
    );
  }

  mediaUrl(path?: string | null): string | undefined {
    return this.api.resolve(path);
  }

  subtitleUrl(subtitle: Subtitle): string | undefined {
    return this.api.resolve(subtitle.url);
  }

  thumbnailUrl(path?: string | null): string | undefined {
    return this.api.resolve(path);
  }

  formatAirDate(value?: string | null): string {
    if (!value) {
      return '';
    }

    try {
      return new Intl.DateTimeFormat('es-ES', {
        day: '2-digit',
        month: 'short',
        year: 'numeric',
      }).format(new Date(value));
    } catch {
      return value;
    }
  }

  // ============================================================
  // Reproductor y progreso
  // ============================================================

  onLoadedMetadata(video: HTMLVideoElement): void {
    this.playerElement = video;
    this.applyResume(video);
  }

  onTimeUpdate(video: HTMLVideoElement): void {
    this.playerElement = video;
    if (Date.now() - this.lastSavedAt < PROGRESS_SAVE_INTERVAL_MS) {
      return;
    }
    this.saveProgress(video, false, false);
  }

  onPause(video: HTMLVideoElement): void {
    this.playerElement = video;
    this.saveProgress(video, false, true);
  }

  onEnded(video: HTMLVideoElement): void {
    this.playerElement = video;
    this.saveProgress(video, true, true);
  }

  applyResume(video: HTMLVideoElement): void {
    const episode = this.selectedEpisode();
    const source = this.selectedVideo();
    if (!episode || !source) {
      return;
    }

    const key = `${episode.id}:${source.id}`;
    if (this.resumeAppliedForKey === key) {
      return;
    }
    if (this.resumeAt <= 0 && this.session() && !this.userStateResolved) {
      return;
    }

    const savedPosition =
      this.userState()?.episodes.find((item) => item.episodeId === episode.id)
        ?.positionSeconds ?? 0;
    const target = this.resumeAt > 0 ? this.resumeAt : savedPosition;
    this.resumeAppliedForKey = key;
    if (this.resumeAt > 0) {
      this.resumeAt = 0;
    }

    if (
      target > 2 &&
      Number.isFinite(video.duration) &&
      target < video.duration - 5
    ) {
      video.currentTime = target;
    }
  }

  private currentPlayer(): HTMLVideoElement | null {
    return this.playerElement ?? this.playerRef()?.nativeElement ?? null;
  }

  private releasePlayer(): void {
    const video = this.currentPlayer();
    if (!video) {
      return;
    }
    video.pause();
    video.querySelectorAll('track').forEach((track) => track.removeAttribute('src'));
    video.removeAttribute('src');
    video.load();
    if (this.playerElement === video) {
      this.playerElement = null;
    }
  }

  /**
   * Captura el progreso actual, corta la petición Range del vídeo y persiste
   * la instantánea. Se usa al cambiar de fuente/episodio y al salir.
   */
  private stopPlayer(): void {
    const video = this.currentPlayer();
    if (!video) {
      this.releasePlayer();
      return;
    }
    const position = video.currentTime;
    const duration = video.duration;
    const episode = this.selectedEpisode();
    this.releasePlayer();
    if (episode && Number.isFinite(position) && position >= 5) {
      this.persistSnapshot(episode.id, position, duration, false);
    }
  }

  private persistSnapshot(
    episodeId: number,
    rawPosition: number,
    rawDuration: number,
    ended: boolean,
  ): void {
    if (!this.session()) {
      return;
    }
    const duration = Number.isFinite(rawDuration) ? Math.floor(rawDuration) : 0;
    const position = ended ? duration : Math.floor(rawPosition);
    if (!ended && position < 5) {
      return;
    }
    if (!ended && position === this.lastSavedPosition) {
      return;
    }
    this.lastSavedPosition = position;

    this.account
      .saveProgress({
        episodeId,
        positionSeconds: Math.max(0, position),
        durationSeconds: duration > 0 ? duration : undefined,
        completed: ended,
      })
      .subscribe({ error: () => undefined });
  }

  private tryResumeCurrentVideo(): void {
    const video = this.currentPlayer();
    if (video && video.readyState >= 1) {
      this.applyResume(video);
    }
  }

  // ============================================================
  // Cuenta: progreso, vistos y valoraciones
  // ============================================================

  toggleEpisodeWatched(episodeId: number): void {
    if (!this.session() || this.stateBusy()) {
      return;
    }

    this.stateBusy.set(true);
    this.account
      .setEpisodeWatched(episodeId, !this.episodeWatched(episodeId))
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: (state) => {
          this.userState.set(state);
          this.stateBusy.set(false);
        },
        error: () => this.stateBusy.set(false),
      });
  }

  episodeWatched(episodeId: number): boolean {
    return (
      this.userState()?.episodes.find((episode) => episode.episodeId === episodeId)?.completed ??
      false
    );
  }

  episodeRating(episodeId: number): number | null {
    return (
      this.userState()?.episodes.find((episode) => episode.episodeId === episodeId)?.rating ?? null
    );
  }

  rateEpisode(value: number): void {
    const episode = this.selectedEpisode();
    if (!episode || !this.session() || this.stateBusy()) {
      return;
    }

    const next = this.episodeRating(episode.id) === value ? null : value;
    this.stateBusy.set(true);
    this.account
      .setEpisodeRating(episode.id, next)
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: (state) => {
          this.userState.set(state);
          this.stateBusy.set(false);
        },
        error: () => this.stateBusy.set(false),
      });
  }

  toggleSeasonWatched(): void {
    if (!this.session() || this.stateBusy()) {
      return;
    }

    this.stateBusy.set(true);
    this.account
      .setSeasonWatched(this.slug, this.seasonNumber, !this.seasonWatched())
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: (state) => {
          this.userState.set(state);
          this.stateBusy.set(false);
        },
        error: () => this.stateBusy.set(false),
      });
  }

  seasonWatched(): boolean {
    return (
      this.userState()?.seasons.find((season) => season.seasonNumber === this.seasonNumber)
        ?.watched ?? false
    );
  }

  private openEpisode(
    episodeNumber: number,
    options: { resumeAt?: number; syncUrl?: boolean } = {},
  ): void {
    if (this.selectedNumber() === episodeNumber && this.selectedEpisode()) {
      return;
    }

    this.stopPlayer();
    this.resumeAt =
      Number.isFinite(options.resumeAt) && (options.resumeAt ?? 0) > 0
        ? (options.resumeAt as number)
        : 0;
    this.selectedNumber.set(episodeNumber);
    this.selectedEpisode.set(null);
    this.selectedVideo.set(null);
    this.loadingEpisode.set(true);
    this.episodeError.set(false);
    this.lastSavedAt = 0;
    this.lastSavedPosition = -1;
    this.resumeAppliedForKey = '';
    this.episodeRequest$.next(episodeNumber);

    if (options.syncUrl !== false) {
      void this.router
        .navigate([], {
          relativeTo: this.route,
          queryParams: { episode: episodeNumber, t: null },
          queryParamsHandling: 'merge',
          replaceUrl: true,
        })
        .catch(() => undefined);
    }
  }

  private saveProgress(video: HTMLVideoElement, ended: boolean, force: boolean): void {
    const episode = this.selectedEpisode();
    if (!this.session() || !episode) {
      return;
    }

    const duration = Math.floor(video.duration || episode.durationSeconds || 0);
    const position = ended ? duration : Math.floor(video.currentTime);

    if (!ended && position < 5) {
      return;
    }
    if (!force && position === this.lastSavedPosition) {
      return;
    }

    this.lastSavedAt = Date.now();
    this.lastSavedPosition = position;

    this.account
      .saveProgress({
        episodeId: episode.id,
        positionSeconds: Math.max(0, position),
        durationSeconds: duration > 0 ? duration : undefined,
        completed: ended,
      })
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: (state) => this.userState.set(state),
        error: () => undefined,
      });
  }

  videoTitle(): string {
    const episode = this.selectedEpisode();
    if (episode) {
      return `T${this.seasonNumber}E${episode.episodeNumber} · ${episode.title}`;
    }
    return 'Reproductor';
  }

  private prepareSeason(state: SeasonRouteState): void {
    this.stopPlayer();
    this.episodeRequest$.next(null);
    this.userStateRequest$.next(null);

    this.slug = state.slug;
    this.seasonNumber = state.seasonNumber;

    this.pendingEpisodeNumber = this.parsePositiveInt(
      this.route.snapshot.queryParamMap.get('episode'),
    );
    this.resumeAt = this.parseResumeSeconds(
      this.route.snapshot.queryParamMap.get('t'),
    );

    this.media.set(null);
    this.season.set(null);
    this.episodePage.set(null);
    this.userState.set(null);
    this.userStateResolved = false;
    this.selectedNumber.set(null);
    this.selectedEpisode.set(null);
    this.selectedVideo.set(null);
    this.loadingEpisode.set(false);
    this.episodeError.set(false);
    this.lastSavedAt = 0;
    this.lastSavedPosition = -1;
    this.resumeAppliedForKey = '';
    this.mediaError.set(false);
    this.episodesError.set(false);
  }

  private parseRouteState(params: ParamMap): SeasonRouteState {
    const rawSeason = Number(params.get('seasonNumber') ?? 1);
    return {
      slug: params.get('slug') ?? '',
      seasonNumber: Number.isFinite(rawSeason) && rawSeason > 0 ? Math.floor(rawSeason) : 1,
    };
  }

  private parsePositiveInt(value: string | null): number | null {
    const parsed = Number(value ?? 0);
    return Number.isFinite(parsed) && parsed > 0 ? Math.floor(parsed) : null;
  }

  private parseResumeSeconds(value: string | null): number {
    const parsed = Number(value ?? 0);
    return Number.isFinite(parsed) && parsed > 0 ? parsed : 0;
  }

  private parseEpisodeQuery(params: ParamMap, query: ParamMap): EpisodeQueryState {
    const rawPage = Number(query.get('page') ?? 0);
    return {
      ...this.parseRouteState(params),
      q: (query.get('q') ?? '').trim(),
      page: Number.isFinite(rawPage) && rawPage > 0 ? Math.floor(rawPage) : 0,
    };
  }

  private currentEpisodeQuery(): EpisodeQueryState {
    const snapshot = this.route.snapshot;
    const state = this.parseEpisodeQuery(snapshot.paramMap, snapshot.queryParamMap);
    return {
      ...state,
      slug: this.slug,
      seasonNumber: this.seasonNumber,
    };
  }

  private navigate(page: number): void {
    this.router.navigate([], {
      relativeTo: this.route,
      queryParams: {
        page: page === 0 ? null : page,
        q: this.search().trim() || null,
      },
      queryParamsHandling: 'merge',
    });
  }

  private neighbour(offset: number): EpisodeSummary | null {
    const episodes = this.episodePage()?.content ?? [];
    const index = episodes.findIndex(
      (episode) => episode.episodeNumber === this.selectedNumber(),
    );

    if (index < 0) {
      return null;
    }

    return episodes[index + offset] ?? null;
  }

  private primaryVideo(videos: VideoSource[] | undefined): VideoSource | null {
    if (!videos?.length) {
      return null;
    }
    return videos.find((video) => video.primary) ?? videos[0];
  }

  private updateSeo(media: MediaDetail, season: Season | null, state: SeasonRouteState): void {
    const seasonTitle = season?.title?.trim() || `Temporada ${state.seasonNumber}`;
    const description =
      season?.synopsis?.trim() ||
      media.synopsis?.trim() ||
      `${media.title} — ${seasonTitle}: episodios, sinopsis y disponibilidad en streaming en AnimeDB.`;
    const imagePath = season?.backdropUrl ?? season?.posterUrl ?? media.backdropUrl ?? media.posterUrl;
    const resolvedImage = imagePath ? (this.api.resolve(imagePath) ?? null) : null;
    const absoluteImage = resolvedImage ? this.seo.absoluteUrl(resolvedImage) : null;
    const path = `/media/${encodeURIComponent(state.slug)}/seasons/${state.seasonNumber}`;

    this.seo.setPage({
      title: `${seasonTitle} de ${media.title} | AnimeDB`,
      description,
      path,
      image: absoluteImage,
      type: 'video.tv_show',
      jsonLd: {
        '@context': 'https://schema.org',
        '@type': 'TVSeason',
        name: seasonTitle,
        seasonNumber: state.seasonNumber,
        description,
        url: this.seo.absoluteUrl(path),
        image: absoluteImage || undefined,
        partOfSeries: {
          '@type': 'TVSeries',
          name: media.title,
        },
      },
    });
  }
}
