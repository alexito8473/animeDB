import { isPlatformBrowser } from '@angular/common';
import { Component, inject, OnInit, PLATFORM_ID, signal } from '@angular/core';
import { ActivatedRoute, RouterLink } from '@angular/router';

import { MediaUserState } from '../../../models/account.model';
import { MediaDetail } from '../../../models/media.model';
import { Subtitle, VideoSource } from '../../../models/video.model';
import { AccountService } from '../../../services/account.service';
import { ApiService } from '../../../services/api.service';
import { MediaService } from '../../../services/media.service';
import {
  categoryLabel,
  durationLabel,
  episodeDurationLabel,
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
  private readonly account = inject(AccountService);
  private readonly api = inject(ApiService);
  private readonly platformId = inject(PLATFORM_ID);

  readonly media = signal<MediaDetail | null>(null);
  readonly selectedVideo = signal<VideoSource | null>(null);
  readonly loading = signal(true);
  readonly error = signal(false);

  readonly session = this.account.session;
  readonly userState = signal<MediaUserState | null>(null);
  readonly stateBusy = signal(false);
  readonly stars = [1, 2, 3, 4, 5];

  readonly categoryLabel = categoryLabel;
  readonly formatLabel = formatLabel;
  readonly statusLabel = statusLabel;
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
    this.media.set(null);
    this.selectedVideo.set(null);
    this.userState.set(null);

    this.mediaService.getBySlug(slug).subscribe({
      next: (media) => {
        this.media.set(media);
        this.selectedVideo.set(this.primaryVideo(media.videos));
        this.loading.set(false);
        if (isPlatformBrowser(this.platformId)) {
          this.loadUserState(slug);
        }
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

  selectVideo(video: VideoSource): void {
    this.selectedVideo.set(video);
  }

  scrollTo(sectionId: string): void {
    if (typeof document === 'undefined') {
      return;
    }
    document.getElementById(sectionId)?.scrollIntoView({ behavior: 'smooth', block: 'start' });
  }

  toggleFavorite(): void {
    const slug = this.media()?.slug;
    const state = this.userState();
    if (!slug || !state || this.stateBusy()) {
      return;
    }

    this.stateBusy.set(true);
    this.account.setFavorite(slug, !state.favorite).subscribe({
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
    this.account.setWatched(slug, !state.watched).subscribe({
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
    this.account.setRating(slug, next).subscribe({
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

  private loadUserState(slug: string): void {
    this.account.ensureSession().subscribe((session) => {
      if (!session) {
        return;
      }
      this.account.getMediaState(slug).subscribe({
        next: (value) => this.userState.set(value),
        error: () => this.userState.set(null),
      });
    });
  }

  private primaryVideo(videos: VideoSource[] | undefined): VideoSource | null {
    if (!videos?.length) {
      return null;
    }
    return videos.find((video) => video.primary) ?? videos[0];
  }
}
