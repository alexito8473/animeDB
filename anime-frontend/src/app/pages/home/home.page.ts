import { Component, inject, OnInit, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { catchError, forkJoin, of } from 'rxjs';

import { MediaCard } from '../../components/media-card/media-card';
import { MediaDetail, MediaSummary } from '../../models/media.model';
import { ApiService } from '../../services/api.service';
import { MediaService } from '../../services/media.service';
import { categoryLabel, formatLabel, statusLabel } from '../../utils/media-labels';

@Component({
  imports: [MediaCard, RouterLink],
  selector: 'app-home',
  styleUrl: './home.page.scss',
  templateUrl: './home.page.html',
})
export class HomePage implements OnInit {
  private readonly mediaService = inject(MediaService);
  private readonly api = inject(ApiService);

  media = signal<MediaSummary[]>([]);
  hero = signal<MediaDetail | null>(null);
  loading = signal(true);
  error = signal(false);

  readonly categoryLabel = categoryLabel;
  readonly formatLabel = formatLabel;
  readonly statusLabel = statusLabel;

  ngOnInit(): void {
    this.loadMedia();
  }

  loadMedia(): void {
    this.loading.set(true);
    this.error.set(false);

    forkJoin({
      media: this.mediaService.getAll({
        page: 0,
        size: 30,
        sort: ['featured,desc', 'releaseYear,desc', 'title,asc'],
      }),
      featured: this.mediaService.getFeatured(6).pipe(catchError(() => of([]))),
    }).subscribe({
      next: ({ media, featured }) => {
        const items = media.content ?? [];
        this.media.set(items);

        const heroSummary = featured[0] ?? items[0] ?? null;
        if (heroSummary) {
          this.mediaService.getBySlug(heroSummary.slug).subscribe({
            next: (detail) => this.hero.set(detail),
            error: () => this.hero.set(null),
          });
        }

        this.loading.set(false);
      },
      error: (err) => {
        console.error('Error al cargar el catálogo:', err);
        this.error.set(true);
        this.loading.set(false);
      },
    });
  }

  heroBackdropUrl(): string | undefined {
    return this.api.resolve(this.hero()?.backdropUrl ?? this.hero()?.posterUrl);
  }

  heroPosterUrl(): string | undefined {
    return this.api.resolve(this.hero()?.posterUrl);
  }

  get anime(): MediaSummary[] {
    return this.media().filter((item) => item.category === 'ANIME');
  }

  get movies(): MediaSummary[] {
    return this.media().filter(
      (item) => item.format === 'MOVIE' && item.category !== 'ANIME',
    );
  }

  get series(): MediaSummary[] {
    return this.media().filter(
      (item) => item.format === 'SERIES' && item.category !== 'ANIME',
    );
  }

  get otherMedia(): MediaSummary[] {
    return this.media().filter((item) =>
      ['OVA', 'ONA', 'SPECIAL', 'SHORT'].includes(item.format),
    );
  }
}
