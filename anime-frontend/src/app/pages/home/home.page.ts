import { Component, inject, OnInit, signal } from '@angular/core';
import { RouterLink } from '@angular/router';

import { MediaCard } from '../../components/media-card/media-card';
import { MediaSummary } from '../../models/media.model';
import { MediaService } from '../../services/media.service';

@Component({
  imports: [MediaCard, RouterLink],
  selector: 'app-home',
  styleUrl: './home.page.scss',
  templateUrl: './home.page.html',
})
export class HomePage implements OnInit {
  private readonly mediaService = inject(MediaService);

  media = signal<MediaSummary[]>([]);
  loading = signal(true);
  error = signal(false);

  ngOnInit(): void {
    this.loadMedia();
  }

  loadMedia(): void {
    this.loading.set(true);
    this.error.set(false);

    this.mediaService
      .getAll({
        page: 0,
        size: 24,
        sort: ['featured,desc', 'releaseYear,desc', 'title,asc'],
      })
      .subscribe({
        next: (response) => {
          this.media.set(response.content ?? []);
          this.loading.set(false);
        },
        error: (err) => {
          console.error('Error al cargar el catálogo:', err);
          this.error.set(true);
          this.loading.set(false);
        },
      });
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
