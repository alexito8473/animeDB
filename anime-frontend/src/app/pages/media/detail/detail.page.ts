import { Component, inject, OnInit, signal } from '@angular/core';
import { ActivatedRoute, RouterLink } from '@angular/router';

import { Episode } from '../../../models/episode.model';
import { MediaDetail } from '../../../models/media.model';
import { Season } from '../../../models/season.model';
import { Subtitle, VideoSource } from '../../../models/video.model';
import { ApiService } from '../../../services/api.service';
import { MediaService } from '../../../services/media.service';
import { SeasonService } from '../../../services/season.service';
import {
  categoryLabel,
  durationLabel,
  episodeDurationLabel,
  episodeStatusLabel,
  formatLabel,
  statusLabel,
} from '../../../utils/media-labels';

@Component({
  imports: [RouterLink],
  selector: 'app-detail',
  styleUrl: './detail.page.scss',
  templateUrl: './detail.page.html',
})
export class DetailPage implements OnInit {
  private readonly route = inject(ActivatedRoute);
  private readonly mediaService = inject(MediaService);
  private readonly seasonService = inject(SeasonService);
  private readonly api = inject(ApiService);

  media: MediaDetail | null = null;
  seasons: Season[] = [];
  loading = signal(true);
  error = signal(false);

  openSeason: number | null = null;
  selectedSeason: number | null = null;
  selectedEpisode: Episode | null = null;
  selectedVideo: VideoSource | null = null;
  loadingSeason: number | null = null;
  seasonsError = false;

  private readonly episodesBySeason = new Map<number, Episode[]>();

  readonly categoryLabel = categoryLabel;
  readonly formatLabel = formatLabel;
  readonly statusLabel = statusLabel;
  readonly episodeStatusLabel = episodeStatusLabel;
  readonly durationLabel = durationLabel;
  readonly episodeDurationLabel = episodeDurationLabel;

  ngOnInit(): void {
    this.load();
  }

  load(): void {
    const slug = this.route.snapshot.paramMap.get('slug');

    if (!slug) {
      this.error.set(true);
      this.loading.set(false);
      return;
    }

    this.loading.set(true);
    this.error.set(false);
    this.seasonsError = false;
    this.media = null;
    this.seasons = [];
    this.selectedEpisode = null;
    this.selectedVideo = null;
    this.selectedSeason = null;
    this.episodesBySeason.clear();
    console.log('Loading media detail for slug:', slug);
    this.mediaService.getBySlug(slug).subscribe({
      next: (media) => {
        this.media = media;
        this.seasons = media.seasons ?? [];
        this.loading.set(false);

        if (media.videos?.length) {
          this.selectedVideo = this.primaryVideo(media.videos);
        }

        if (this.seasons.length > 0) {
          this.openSeason = this.seasons[0].seasonNumber;
          this.loadEpisodes(this.seasons[0].seasonNumber);
        }
        console.log('Media detail loaded:', media);
      },
      error: (err) => {
        console.error('Error al cargar el medio:', err);
        this.error.set(true);
        this.loading.set(false);
      },
    });
  }

  retry(): void {
    this.load();
  }

  toggleSeason(seasonNumber: number): void {
    if (this.openSeason === seasonNumber) {
      this.openSeason = null;
      return;
    }

    this.openSeason = seasonNumber;

    if (!this.episodesBySeason.has(seasonNumber)) {
      this.loadEpisodes(seasonNumber);
    }
  }

  episodesFor(seasonNumber: number): Episode[] {
    return this.episodesBySeason.get(seasonNumber) ?? [];
  }

  selectEpisode(seasonNumber: number, episode: Episode): void {
    this.selectedSeason = seasonNumber;
    this.selectedEpisode = episode;
    this.selectedVideo = this.primaryVideo(episode.videos);
  }

  selectVideo(video: VideoSource): void {
    this.selectedVideo = video;
  }

  posterUrl(): string | undefined {
    return this.api.resolve(this.media?.posterUrl);
  }

  backdropUrl(): string | undefined {
    return this.api.resolve(this.media?.backdropUrl);
  }

  mediaUrl(path?: string | null): string | undefined {
    return this.api.resolve(path);
  }

  subtitleUrl(subtitle: Subtitle): string | undefined {
    return this.api.resolve(subtitle.url);
  }

  videoTitle(): string {
    if (this.selectedEpisode) {
      const season = this.selectedSeason ?? '';
      return `T${season}E${this.selectedEpisode.episodeNumber} · ${this.selectedEpisode.title}`;
    }
    return this.media?.title ?? 'Reproductor';
  }

  private loadEpisodes(seasonNumber: number): void {
    const slug = this.route.snapshot.paramMap.get('slug');

    if (!slug) {
      return;
    }

    this.loadingSeason = seasonNumber;
    this.seasonsError = false;

    this.seasonService.getEpisodes(slug, seasonNumber).subscribe({
      next: (episodes) => {
        this.episodesBySeason.set(seasonNumber, episodes);
        this.loadingSeason = null;
      },
      error: (err) => {
        console.error('Error al cargar los episodios:', err);
        this.seasonsError = true;
        this.loadingSeason = null;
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
