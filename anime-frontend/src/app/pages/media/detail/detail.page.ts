import { Component, inject, OnInit, signal } from '@angular/core';
import { ActivatedRoute, RouterLink } from '@angular/router';

import { MediaDetail } from '../../../models/media.model';
import { Subtitle, VideoSource } from '../../../models/video.model';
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
  private readonly api = inject(ApiService);

  readonly media = signal<MediaDetail | null>(null);
  readonly selectedVideo = signal<VideoSource | null>(null);
  readonly loading = signal(true);
  readonly error = signal(false);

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

    this.mediaService.getBySlug(slug).subscribe({
      next: (media) => {
        this.media.set(media);
        this.selectedVideo.set(this.primaryVideo(media.videos));
        this.loading.set(false);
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

  private primaryVideo(videos: VideoSource[] | undefined): VideoSource | null {
    if (!videos?.length) {
      return null;
    }
    return videos.find((video) => video.primary) ?? videos[0];
  }
}
