import {
  afterNextRender,
  Component,
  inject,
  OnDestroy,
  OnInit,
  PLATFORM_ID,
  signal,
} from '@angular/core';
import { isPlatformBrowser } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { Subscription } from 'rxjs';

import { Episode, EpisodeSummary } from '../../../models/episode.model';
import { MediaUserState } from '../../../models/account.model';
import { MediaDetail, PageResponse } from '../../../models/media.model';
import { Season } from '../../../models/season.model';
import { Subtitle, VideoSource } from '../../../models/video.model';
import { AccountService } from '../../../services/account.service';
import { ApiService } from '../../../services/api.service';
import { MediaService } from '../../../services/media.service';
import { SeasonService } from '../../../services/season.service';
import {
  episodeDurationLabel,
  episodeStatusLabel,
} from '../../../utils/media-labels';

const PAGE_SIZE = 24;
const EPISODE_VIEW_KEY = 'animedb.episode-view';

type EpisodeView = 'grid' | 'list';

@Component({
  imports: [FormsModule, RouterLink],
  selector: 'app-season',
  styleUrl: './season.page.scss',
  templateUrl: './season.page.html',
})
export class SeasonPage implements OnInit, OnDestroy {
  private readonly route = inject(ActivatedRoute);
  private readonly router = inject(Router);
  private readonly mediaService = inject(MediaService);
  private readonly seasonService = inject(SeasonService);
  private readonly account = inject(AccountService);
  private readonly api = inject(ApiService);
  private readonly platformId = inject(PLATFORM_ID);

  private querySubscription?: Subscription;
  private pendingEpisodeNumber: number | null = null;
  private resumeAt = 0;
  private lastSavedAt = 0;
  private lastSavedPosition = -1;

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
    this.slug = this.route.snapshot.paramMap.get('slug') ?? '';
    this.seasonNumber = Number(this.route.snapshot.paramMap.get('seasonNumber') ?? 1);

    const episodeParam = Number(this.route.snapshot.queryParamMap.get('episode') ?? 0);
    this.pendingEpisodeNumber = episodeParam > 0 ? episodeParam : null;

    const resumeParam = Number(this.route.snapshot.queryParamMap.get('t') ?? 0);
    this.resumeAt = Number.isFinite(resumeParam) && resumeParam > 0 ? resumeParam : 0;

    if (!this.slug) {
      this.mediaError.set(true);
      this.loadingMedia.set(false);
      this.episodesError.set(true);
      this.loadingEpisodes.set(false);
      return;
    }

    this.loadMedia();

    this.querySubscription = this.route.queryParamMap.subscribe((params) => {
      this.search.set(params.get('q') ?? '');
      this.page.set(Math.max(0, Number(params.get('page') ?? 0) || 0));
      this.loadEpisodes();
    });
  }

  ngOnDestroy(): void {
    this.querySubscription?.unsubscribe();
  }

  loadMedia(): void {
    this.loadingMedia.set(true);
    this.mediaError.set(false);

    this.mediaService.getBySlug(this.slug).subscribe({
      next: (media) => {
        this.media.set(media);
        this.season.set(
          media.seasons.find((item) => item.seasonNumber === this.seasonNumber) ?? null,
        );
        this.loadingMedia.set(false);

        if (isPlatformBrowser(this.platformId)) {
          this.loadUserState();
        }

        if (this.pendingEpisodeNumber != null) {
          const episodeNumber = this.pendingEpisodeNumber;
          this.pendingEpisodeNumber = null;
          this.openEpisode(episodeNumber);
        }
      },
      error: (err) => {
        console.error('Error al cargar el título:', err);
        this.mediaError.set(true);
        this.loadingMedia.set(false);
      },
    });
  }

  loadEpisodes(): void {
    this.loadingEpisodes.set(true);
    this.episodesError.set(false);

    this.seasonService
      .getEpisodePage(this.slug, this.seasonNumber, this.page(), PAGE_SIZE, this.search())
      .subscribe({
        next: (response) => {
          this.episodePage.set(response);
          this.page.set(response.number);
          this.loadingEpisodes.set(false);
        },
        error: (err) => {
          console.error('Error al cargar los episodios:', err);
          this.episodesError.set(true);
          this.episodePage.set(null);
          this.loadingEpisodes.set(false);
        },
      });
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
    this.selectedVideo.set(video);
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
  // Cuenta: progreso, vistos y valoraciones
  // ============================================================

  onTimeUpdate(video: HTMLVideoElement): void {
    if (Date.now() - this.lastSavedAt < 12000) {
      return;
    }
    this.saveProgress(video, false, false);
  }

  onPause(video: HTMLVideoElement): void {
    this.saveProgress(video, false, true);
  }

  onEnded(video: HTMLVideoElement): void {
    this.saveProgress(video, true, true);
  }

  applyResume(video: HTMLVideoElement): void {
    const episodeId = this.selectedEpisode()?.id;
    const savedPosition = episodeId
      ? (this.userState()?.episodes.find((episode) => episode.episodeId === episodeId)
          ?.positionSeconds ?? 0)
      : 0;

    const target = this.resumeAt > 0 ? this.resumeAt : savedPosition;
    this.resumeAt = 0;

    if (target > 2 && Number.isFinite(video.duration) && target < video.duration - 5) {
      video.currentTime = target;
    }
  }

  toggleEpisodeWatched(episodeId: number): void {
    if (!this.session() || this.stateBusy()) {
      return;
    }

    this.stateBusy.set(true);
    this.account.setEpisodeWatched(episodeId, !this.episodeWatched(episodeId)).subscribe({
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
    this.account.setEpisodeRating(episode.id, next).subscribe({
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
    this.account.setSeasonWatched(this.slug, this.seasonNumber, !this.seasonWatched()).subscribe({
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

  private openEpisode(episodeNumber: number): void {
    if (this.selectedNumber() === episodeNumber && this.selectedEpisode()) {
      return;
    }

    this.selectedNumber.set(episodeNumber);
    this.loadingEpisode.set(true);
    this.episodeError.set(false);
    this.selectedVideo.set(null);
    this.lastSavedPosition = -1;

    this.seasonService.getEpisode(this.slug, this.seasonNumber, episodeNumber).subscribe({
      next: (episode) => {
        this.selectedEpisode.set(episode);
        this.selectedVideo.set(this.primaryVideo(episode.videos));
        this.loadingEpisode.set(false);
      },
      error: (err) => {
        console.error('Error al cargar el episodio:', err);
        this.episodeError.set(true);
        this.loadingEpisode.set(false);
      },
    });
  }

  private loadUserState(): void {
    this.account.ensureSession().subscribe((session) => {
      if (!session) {
        return;
      }
      this.account.getMediaState(this.slug).subscribe({
        next: (state) => this.userState.set(state),
        error: () => this.userState.set(null),
      });
    });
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

  private navigate(page: number): void {
    this.router.navigate([], {
      relativeTo: this.route,
      queryParams: {
        page: page === 0 ? null : page,
        q: this.search().trim() || null,
      },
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
}
