import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { RouterLink } from '@angular/router';

import {
  MediaCategory,
  MediaFormat,
  MediaStatus,
  MediaSummary,
} from '../../../models/media.model';
import { ApiService } from '../../../services/api.service';
import { MediaService } from '../../../services/media.service';
import { categoryLabel, formatLabel, statusLabel } from '../../../utils/media-labels';

@Component({
  imports: [FormsModule, RouterLink],
  selector: 'app-admin-media-list',
  styleUrl: './admin-media-list.page.scss',
  templateUrl: './admin-media-list.page.html',
})
export class AdminMediaListPage implements OnInit {
  private readonly mediaService = inject(MediaService);
  private readonly api = inject(ApiService);

  readonly media = signal<MediaSummary[]>([]);
  readonly loading = signal(true);
  readonly error = signal(false);

  search = '';
  category: MediaCategory | '' = '';
  format: MediaFormat | '' = '';
  status: MediaStatus | '' = '';
  readonly page = signal(0);
  size = 20;
  readonly totalPages = signal(0);
  readonly totalElements = signal(0);

  readonly categoryLabel = categoryLabel;
  readonly formatLabel = formatLabel;
  readonly statusLabel = statusLabel;

  readonly categories: { label: string; value: MediaCategory | '' }[] = [
    { label: 'Todas', value: '' },
    { label: 'Anime', value: 'ANIME' },
    { label: 'Caricaturas', value: 'CARTOON' },
    { label: 'Acción real', value: 'LIVE_ACTION' },
    { label: 'Otros', value: 'OTHER' },
  ];

  readonly formats: { label: string; value: MediaFormat | '' }[] = [
    { label: 'Todos', value: '' },
    { label: 'Series', value: 'SERIES' },
    { label: 'Películas', value: 'MOVIE' },
    { label: 'OVAs', value: 'OVA' },
    { label: 'ONAs', value: 'ONA' },
    { label: 'Especiales', value: 'SPECIAL' },
    { label: 'Cortos', value: 'SHORT' },
  ];

  readonly statuses: { label: string; value: MediaStatus | '' }[] = [
    { label: 'Todos', value: '' },
    { label: 'En emisión', value: 'ONGOING' },
    { label: 'Finalizado', value: 'FINISHED' },
    { label: 'Próximamente', value: 'UPCOMING' },
    { label: 'Cancelado', value: 'CANCELLED' },
  ];

  ngOnInit(): void {
    this.load();
  }

  load(): void {
    this.loading.set(true);
    this.error.set(false);

    this.mediaService
      .getAll({
        page: this.page(),
        size: this.size,
        search: this.search.trim() || undefined,
        category: this.category || undefined,
        format: this.format || undefined,
        status: this.status || undefined,
        sort: ['title,asc'],
      })
      .subscribe({
        next: (response) => {
          this.media.set(response.content ?? []);
          this.page.set(response.number);
          this.totalPages.set(response.totalPages);
          this.totalElements.set(response.totalElements);
          this.loading.set(false);
        },
        error: (err) => {
          console.error('Error al cargar los medios:', err);
          this.error.set(true);
          this.loading.set(false);
        },
      });
  }

  applyFilters(): void {
    this.page.set(0);
    this.load();
  }

  resetFilters(): void {
    this.search = '';
    this.category = '';
    this.format = '';
    this.status = '';
    this.applyFilters();
  }

  changePage(page: number): void {
    if (page < 0 || page >= this.totalPages()) {
      return;
    }
    this.page.set(page);
    this.load();
  }

  posterUrl(media: MediaSummary): string | undefined {
    return this.api.resolve(media.posterUrl);
  }
}
