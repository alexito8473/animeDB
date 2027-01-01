import { isPlatformBrowser } from '@angular/common';
import {
  ChangeDetectionStrategy,
  Component,
  computed,
  DestroyRef,
  ElementRef,
  inject,
  OnInit,
  PLATFORM_ID,
  signal,
  viewChild,
} from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { ActivatedRoute, RouterLink } from '@angular/router';
import { catchError, EMPTY, map, merge, of, Subject, switchMap } from 'rxjs';

import { MediaCard } from '../../../components/media-card/media-card';
import { MediaUserState } from '../../../models/account.model';
import { MediaDetail, MediaSummary } from '../../../models/media.model';
import { Subtitle, VideoSource } from '../../../models/video.model';
import { AccountService } from '../../../services/account.service';
import { ApiService } from '../../../services/api.service';
import { MediaService } from '../../../services/media.service';
import { SeoService } from '../../../services/seo.service';
import { ToastService } from '../../../services/toast.service';
import {
  categoryLabel,
  demographicLabel,
  durationLabel,
  episodeDurationLabel,
  formatLabel,
  statusLabel,
} from '../../../utils/media-labels';

const PROGRESS_SAVE_INTERVAL_MS = 12_000;
const SYNOPSIS_COLLAPSED_LENGTH = 300;

interface FactItem {
  label: string;
  value: string;
}

interface SectionLink {
  id: string;
  label: string;
}

@Component({
  imports: [RouterLink, MediaCard],
  selector: 'app-detail',
  styleUrl: './detail.page.scss',
  templateUrl: './detail.page.html',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class DetailPage implements OnInit {
  private readonly route = inject(ActivatedRoute);
  private readonly mediaService = inject(MediaService);
  private readonly account = inject(AccountService);
  private readonly api = inject(ApiService);
  private readonly seo = inject(SeoService);
  private readonly toast = inject(ToastService);
  private readonly platformId = inject(PLATFORM_ID);
  private readonly destroyRef = inject(DestroyRef);

  private readonly reload$ = new Subject<void>();
  private readonly userStateRequest$ = new Subject<string | null>();
  private readonly playerRef = viewChild<ElementRef<HTMLVideoElement>>('player');

  private pendingResumeAt = 0;
  private resumeAppliedForKey = '';
  private lastSavedAt = 0;
  private lastSavedPosition = -1;
  private playerElement: HTMLVideoElement | null = null;

  readonly media = signal<MediaDetail | null>(null);
  readonly selectedVideo = signal<VideoSource | null>(null);
  readonly loading = signal(true);
  readonly error = signal(false);

  readonly session = this.account.session;
  readonly userState = signal<MediaUserState | null>(null);
  readonly stateBusy = signal(false);
  readonly stars = [1, 2, 3, 4, 5];

  readonly synopsisExpanded = signal(false);
  readonly lightboxIndex = signal<number | null>(null);
  readonly related = signal<MediaSummary[]>([]);

  readonly categoryLabel = categoryLabel;
  readonly formatLabel = formatLabel;
  readonly statusLabel = statusLabel;
  readonly durationLabel = durationLabel;
  readonly episodeDurationLabel = episodeDurationLabel;

  readonly hasLongSynopsis = computed(() => {
    const synopsis = this.media()?.synopsis?.trim() ?? '';
    return synopsis.length > SYNOPSIS_COLLAPSED_LENGTH;
  });

  readonly activeLightbox = computed(() => {
    const index = this.lightboxIndex();
    const gallery = this.media()?.gallery ?? [];
    if (index === null || index < 0 || index >= gallery.length) {
      return null;
    }
    return { image: gallery[index], index };
  });

  /** Progreso de episodios vistos para series. */
  readonly episodeProgress = computed(() => {
    const data = this.media();
    const state = this.userState();
    if (!data || !state || data.episodeCount <= 0) {
      return null;
    }
    const watched = state.episodes.filter((episode) => episode.completed).length;
    const total = data.episodeCount;
    return {
      watched,
      total,
      percent: Math.min(100, Math.round((watched / total) * 100)),
    };
  });

  /** Progreso de reproducción para películas o vídeos directos. */
  readonly watchProgress = computed(() => {
    const data = this.media();
    const state = this.userState();
    if (!data || !state || state.positionSeconds < 5) {
      return null;
    }
    const video = this.selectedVideo();
    const duration =
      video?.durationSeconds ?? (data.durationMinutes ? data.durationMinutes * 60 : 0);
    if (duration <= 0) {
      return null;
    }
    return {
      percent: Math.min(100, Math.round((state.positionSeconds / duration) * 100)),
      position: this.formatTime(state.positionSeconds),
      duration: this.formatTime(duration),
    };
  });

  readonly facts = computed<FactItem[]>(() => {
    const data = this.media();
    if (!data) {
      return [];
    }
    const facts: FactItem[] = [];
    const push = (label: string, value?: string | number | null) => {
      if (value === null || value === undefined) {
        return;
      }
      const text = String(value).trim();
      if (text) {
        facts.push({ label, value: text });
      }
    };

    push('Formato', this.formatLabel(data.format));
    push('Categoría', this.categoryLabel(data.category));
    push('Estado', this.statusLabel(data.status));
    if (data.releaseYear) {
      const years =
        data.endYear && data.endYear !== data.releaseYear
          ? `${data.releaseYear} – ${data.endYear}`
          : `${data.releaseYear}`;
      push('Año', years);
    } else {
      push('Año', 'Desconocido');
    }
    push('Demografía', demographicLabel(data.demographic));
    if (data.minAge !== null && data.minAge !== undefined) {
      push('Clasificación', data.minAge <= 0 ? 'Para todos' : `+${data.minAge}`);
    }
    if (data.durationMinutes) {
      push('Duración', this.durationLabel(data.durationMinutes));
    }
    if (data.episodeDurationMinutes) {
      push('Por episodio', this.episodeDurationLabel(data.episodeDurationMinutes));
    }
    if (data.seasonCount > 0) {
      push('Temporadas', data.seasonCount);
    }
    if (data.episodeCount > 0) {
      push('Episodios', data.episodeCount);
    }
    push('País', data.country);
    push('Estudio', data.studio);
    return facts;
  });

  readonly sectionLinks = computed<SectionLink[]>(() => {
    const data = this.media();
    if (!data) {
      return [];
    }
    const links: SectionLink[] = [];
    if (data.videos?.length) {
      links.push({ id: 'player', label: 'Reproductor' });
    }
    if (data.seasons?.length) {
      links.push({ id: 'seasons', label: 'Temporadas' });
    }
    if (data.gallery?.length) {
      links.push({ id: 'gallery', label: 'Galería' });
    }
    links.push({ id: 'details', label: 'Ficha' });
    return links;
  });

  ngOnInit(): void {
    // Al salir de la ficha se corta cualquier descarga de vídeo en curso y se
    // guarda una última instantánea del progreso (sin dejar peticiones vivas).
    this.destroyRef.onDestroy(() => {
      const video = this.currentPlayer();
      if (video) {
        const position = video.currentTime;
        const duration = video.duration;
        this.releasePlayer();
        if (Number.isFinite(position) && position >= 5) {
          this.persistSnapshot(position, duration, false);
        }
      }
    });

    if (isPlatformBrowser(this.platformId)) {
      const onKeydown = (event: KeyboardEvent) => {
        if (this.lightboxIndex() === null) {
          return;
        }
        if (event.key === 'Escape') {
          event.preventDefault();
          this.closeGallery();
        } else if (event.key === 'ArrowRight') {
          event.preventDefault();
          this.stepGallery(1);
        } else if (event.key === 'ArrowLeft') {
          event.preventDefault();
          this.stepGallery(-1);
        }
      };
      document.addEventListener('keydown', onKeydown);
      this.destroyRef.onDestroy(() => document.removeEventListener('keydown', onKeydown));
    }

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
        if (!slug || slug !== this.media()?.slug) {
          return;
        }
        this.userState.set(state);
        if (state) {
          this.tryResumeCurrentVideo();
        }
      });

    merge(
      this.route.paramMap.pipe(map((params) => params.get('slug') ?? '')),
      this.reload$.pipe(map(() => this.route.snapshot.paramMap.get('slug') ?? '')),
    )
      .pipe(
        switchMap((slug) => {
          this.userStateRequest$.next(null);
          this.releasePlayer();
          this.resetNavigationState();

          if (!slug) {
            this.error.set(true);
            this.loading.set(false);
            return EMPTY;
          }

          this.loading.set(true);
          this.error.set(false);

          return this.mediaService.getBySlug(slug).pipe(
            map((media) => ({ media, failed: false as const })),
            catchError((err) => {
              console.error('Error al cargar el medio:', err);
              return of({ media: null, failed: true as const });
            }),
          );
        }),
        takeUntilDestroyed(this.destroyRef),
      )
      .subscribe(({ media, failed }) => {
        if (failed || !media) {
          this.error.set(true);
          this.loading.set(false);
          return;
        }
        this.applyMedia(media);
      });
  }

  retry(): void {
    this.reload$.next();
  }

  selectVideo(video: VideoSource): void {
    if (this.selectedVideo()?.id === video.id) {
      return;
    }
    // Guarda el punto actual antes de cortar la fuente para reanudar ahí mismo
    // en la nueva fuente.
    const player = this.currentPlayer();
    let resumeAt = 0;
    if (player) {
      const position = player.currentTime;
      if (Number.isFinite(position) && position >= 5) {
        resumeAt = Math.floor(position);
        this.persistSnapshot(position, player.duration, false);
      }
    }
    // Cortar la petición Range de la fuente anterior antes de montar la nueva.
    this.releasePlayer();
    this.selectedVideo.set(video);
    this.pendingResumeAt = resumeAt;
    this.resumeAppliedForKey = '';
    this.lastSavedAt = 0;
    this.lastSavedPosition = -1;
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

  private currentPlayer(): HTMLVideoElement | null {
    return this.playerElement ?? this.playerRef()?.nativeElement ?? null;
  }

  scrollTo(sectionId: string): void {
    if (typeof document === 'undefined') {
      return;
    }
    document.getElementById(sectionId)?.scrollIntoView({ behavior: 'smooth', block: 'start' });
  }

  startPlayback(): void {
    this.scrollTo('player');
    const video = this.currentPlayer();
    if (video) {
      void video.play().catch(() => undefined);
    }
  }

  toggleSynopsis(): void {
    this.synopsisExpanded.update((expanded) => !expanded);
  }

  openGallery(index: number): void {
    const count = this.media()?.gallery.length ?? 0;
    if (index < 0 || index >= count) {
      return;
    }
    this.lightboxIndex.set(index);
  }

  closeGallery(): void {
    this.lightboxIndex.set(null);
  }

  stepGallery(delta: number): void {
    const count = this.media()?.gallery.length ?? 0;
    const current = this.lightboxIndex();
    if (current === null || count === 0) {
      return;
    }
    this.lightboxIndex.set((current + delta + count) % count);
  }

  trailerLink(): string | undefined {
    return this.api.resolve(this.media()?.trailerUrl);
  }

  async share(): Promise<void> {
    const media = this.media();
    if (!media || !isPlatformBrowser(this.platformId)) {
      return;
    }
    const url = `${window.location.origin}/media/${encodeURIComponent(media.slug)}`;
    try {
      const navigatorWithShare = navigator as Navigator & {
        share?: (data: { title: string; url: string }) => Promise<void>;
      };
      if (typeof navigatorWithShare.share === 'function') {
        await navigatorWithShare.share({ title: media.title, url });
        return;
      }
      if (navigator.clipboard?.writeText) {
        await navigator.clipboard.writeText(url);
        this.toast.success('Enlace copiado al portapapeles');
        return;
      }
      this.toast.info(url);
    } catch {
      // El usuario canceló el diálogo nativo de compartir.
    }
  }

  // ============================================================
  // Progreso del reproductor (películas y vídeos directos)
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
    const media = this.media();
    if (!media) {
      return;
    }
    const state = this.userState();
    if (!state && this.pendingResumeAt <= 0) {
      return;
    }

    const key = `${media.id}:${this.selectedVideo()?.id ?? 0}`;
    if (this.resumeAppliedForKey === key) {
      return;
    }

    const saved =
      this.pendingResumeAt > 0 ? this.pendingResumeAt : Math.floor(state?.positionSeconds ?? 0);
    this.resumeAppliedForKey = key;
    this.pendingResumeAt = 0;
    this.lastSavedPosition = saved;

    if (saved > 2 && Number.isFinite(video.duration) && saved < video.duration - 5) {
      video.currentTime = saved;
    }
  }

  resumeLabel(): string | null {
    const state = this.userState();
    const position = Math.floor(state?.positionSeconds ?? 0);
    if (!this.session() || position < 5) {
      return null;
    }
    return this.formatTime(position);
  }

  formatTime(totalSeconds: number): string {
    const seconds = Math.max(0, Math.floor(totalSeconds));
    const hours = Math.floor(seconds / 3600);
    const minutes = Math.floor((seconds % 3600) / 60);
    const remaining = seconds % 60;
    const pad = (value: number) => value.toString().padStart(2, '0');
    return hours > 0
      ? `${hours}:${pad(minutes)}:${pad(remaining)}`
      : `${minutes}:${pad(remaining)}`;
  }

  // ============================================================
  // Estado de cuenta
  // ============================================================

  toggleFavorite(): void {
    const slug = this.media()?.slug;
    const state = this.userState();
    if (!slug || !state || this.stateBusy()) {
      return;
    }

    this.stateBusy.set(true);
    this.account
      .setFavorite(slug, !state.favorite)
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: (value) => {
          this.userState.set(value);
          this.stateBusy.set(false);
        },
        error: () => this.stateBusy.set(false),
      });
  }

  toggleWatched(): void {
    const slug = this.media()?.slug;
    const state = this.userState();
    if (!slug || !state || this.stateBusy()) {
      return;
    }

    this.stateBusy.set(true);
    this.account
      .setWatched(slug, !state.watched)
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: (value) => {
          this.userState.set(value);
          this.stateBusy.set(false);
        },
        error: () => this.stateBusy.set(false),
      });
  }

  rate(value: number): void {
    const slug = this.media()?.slug;
    const state = this.userState();
    if (!slug || !state || this.stateBusy()) {
      return;
    }

    const next = state.rating === value ? null : value;
    this.stateBusy.set(true);
    this.account
      .setRating(slug, next)
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: (result) => {
          this.userState.set(result);
          this.stateBusy.set(false);
        },
        error: () => this.stateBusy.set(false),
      });
  }

  toggleSeasonWatched(seasonNumber: number): void {
    const slug = this.media()?.slug;
    if (!slug || this.stateBusy()) {
      return;
    }

    this.stateBusy.set(true);
    this.account
      .setSeasonWatched(slug, seasonNumber, !this.seasonWatched(seasonNumber))
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: (value) => {
          this.userState.set(value);
          this.stateBusy.set(false);
        },
        error: () => this.stateBusy.set(false),
      });
  }

  seasonWatched(seasonNumber: number): boolean {
    return (
      this.userState()?.seasons.find((season) => season.seasonNumber === seasonNumber)?.watched ??
      false
    );
  }

  redirectToLogin(): string {
    return `/media/${this.media()?.slug ?? ''}`;
  }

  posterUrl(): string | undefined {
    return this.api.resolve(this.media()?.posterUrl);
  }

  backdropUrl(): string | undefined {
    return this.api.resolve(this.media()?.backdropUrl);
  }

  mediaUrl(path?: string | null): string | undefined {
    return this.api.resolve(path);
  }

  subtitleUrl(subtitle: Subtitle): string | undefined {
    return this.api.resolve(subtitle.url);
  }

  // ============================================================
  // Internos
  // ============================================================

  private resetNavigationState(): void {
    this.media.set(null);
    this.selectedVideo.set(null);
    this.userState.set(null);
    this.synopsisExpanded.set(false);
    this.lightboxIndex.set(null);
    this.related.set([]);
    this.pendingResumeAt = 0;
    this.resumeAppliedForKey = '';
    this.lastSavedAt = 0;
    this.lastSavedPosition = -1;
  }

  private applyMedia(media: MediaDetail): void {
    this.media.set(media);
    this.selectedVideo.set(this.primaryVideo(media.videos));
    this.loading.set(false);
    this.updateSeo(media);
    this.loadRelated(media);

    if (isPlatformBrowser(this.platformId)) {
      this.userStateRequest$.next(media.slug);
    }
  }

  private loadRelated(media: MediaDetail): void {
    this.related.set([]);
    const genre = media.genres[0];
    const getAll = this.mediaService.getAll?.bind(this.mediaService);
    if (!genre?.slug || !getAll) {
      return;
    }
    getAll({ genre: genre.slug, size: 8, page: 0 })
      .pipe(
        catchError(() => of(null)),
        takeUntilDestroyed(this.destroyRef),
      )
      .subscribe((page) => {
        if (!page || this.media()?.id !== media.id) {
          return;
        }
        this.related.set(
          page.content.filter((item) => item.id !== media.id).slice(0, 6),
        );
      });
  }

  private tryResumeCurrentVideo(): void {
    const video = this.currentPlayer();
    if (video && video.readyState >= 1) {
      this.applyResume(video);
    }
  }

  private saveProgress(video: HTMLVideoElement, ended: boolean, force: boolean): void {
    const media = this.media();
    if (!this.session() || !media) {
      return;
    }

    const duration = Math.floor(video.duration || 0);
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
        mediaId: media.id,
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

  /**
   * Último guardado al abandonar la ficha. La petición es corta y se cierra
   * sola al recibir respuesta; no se vincula al ciclo de vida del componente
   * porque el componente ya se está destruyendo.
   */
  private persistSnapshot(
    rawPosition: number,
    rawDuration: number,
    ended: boolean,
  ): void {
    const media = this.media();
    if (!this.session() || !media) {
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
    this.account
      .saveProgress({
        mediaId: media.id,
        positionSeconds: Math.max(0, position),
        durationSeconds: duration > 0 ? duration : undefined,
        completed: ended,
      })
      .subscribe({ error: () => undefined });
  }

  private updateSeo(media: MediaDetail): void {
    const description =
      media.synopsis?.trim() ||
      `${media.title}: descubre la sinopsis, temporadas y dónde verla en AnimeDB.`;
    const imagePath = media.backdropUrl ?? media.posterUrl ?? null;
    const image = imagePath ? (this.api.resolve(imagePath) ?? null) : null;
    const path = `/media/${encodeURIComponent(media.slug)}`;
    const absoluteImage = image ? this.seo.absoluteUrl(image) : null;

    this.seo.setPage({
      title: `${media.title} | AnimeDB`,
      description,
      path,
      image: absoluteImage,
      type: media.format === 'MOVIE' ? 'video.movie' : 'video.tv_show',
      jsonLd: {
        '@context': 'https://schema.org',
        '@type': media.format === 'MOVIE' ? 'Movie' : 'TVSeries',
        name: media.title,
        alternateName: media.originalTitle || undefined,
        description,
        url: this.seo.absoluteUrl(path),
        image: absoluteImage || undefined,
        genre: media.genres.map((genre) => genre.name),
        datePublished: media.releaseYear ? `${media.releaseYear}` : undefined,
        numberOfSeasons: media.seasonCount > 0 ? media.seasonCount : undefined,
        numberOfEpisodes: media.episodeCount > 0 ? media.episodeCount : undefined,
      },
    });
  }

  private primaryVideo(videos: VideoSource[] | undefined): VideoSource | null {
    if (!videos?.length) {
      return null;
    }
    return videos.find((video) => video.primary) ?? videos[0];
  }
}
