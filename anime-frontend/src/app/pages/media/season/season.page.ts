import {
  afterNextRender,
  Component,
  inject,
  OnDestroy,
  OnInit,
  signal,
} from '@angular/core';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { Subscription } from 'rxjs';

import { Episode, EpisodeSummary } from '../../../models/episode.model';
import { MediaDetail, PageResponse } from '../../../models/media.model';
import { Season } from '../../../models/season.model';
import { Subtitle, VideoSource } from '../../../models/video.model';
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
  private readonly api = inject(ApiService);

  private querySubscription?: Subscription;

  slug = '';
  seasonNumber = 1;

  readonly media = signal<MediaDetail | null>(null);
  readonly season = signal<Season | null>(null);
  readonly episodePage = signal<PageResponse<EpisodeSummary> | null>(null);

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
    if (this.selectedNumber() === summary.episodeNumber && this.selectedEpisode()) {
      return;
    }

    this.selectedNumber.set(summary.episodeNumber);
    this.loadingEpisode.set(true);
    this.episodeError.set(false);
    this.selectedVideo.set(null);

    this.seasonService
      .getEpisode(this.slug, this.seasonNumber, summary.episodeNumber)
      .subscribe({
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
