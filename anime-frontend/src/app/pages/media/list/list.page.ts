import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, RouterLink } from '@angular/router';

import { MediaCard } from '../../../components/media-card/media-card';
import {
  MediaCategory,
  MediaFormat,
  MediaSummary,
} from '../../../models/media.model';
import { MediaService } from '../../../services/media.service';

@Component({
  imports: [FormsModule, MediaCard, RouterLink],
  selector: 'app-list',
  styleUrl: './list.page.scss',
  templateUrl: './list.page.html',
})
export class ListPage implements OnInit {
  private readonly mediaService = inject(MediaService);
  private readonly route = inject(ActivatedRoute);

  readonly media = signal<MediaSummary[]>([]);
  readonly loading = signal(true);
  readonly error = signal(false);

  search = '';
  selectedCategory: MediaCategory | '' = '';
  selectedFormat: MediaFormat | '' = '';
  readonly page = signal(0);
  size = 12;
  readonly totalPages = signal(0);
  readonly totalElements = signal(0);

  readonly categories: { label: string; value: MediaCategory | '' }[] = [
    { label: 'Todas las categorías', value: '' },
    { label: 'Anime', value: 'ANIME' },
    { label: 'Caricaturas', value: 'CARTOON' },
    { label: 'Acción real', value: 'LIVE_ACTION' },
    { label: 'Otros', value: 'OTHER' },
  ];

  readonly formats: { label: string; value: MediaFormat | '' }[] = [
    { label: 'Todos los formatos', value: '' },
    { label: 'Series', value: 'SERIES' },
    { label: 'Películas', value: 'MOVIE' },
    { label: 'OVAs', value: 'OVA' },
    { label: 'ONAs', value: 'ONA' },
    { label: 'Especiales', value: 'SPECIAL' },
    { label: 'Cortos', value: 'SHORT' },
  ];

  ngOnInit(): void {
    const params = this.route.snapshot.queryParamMap;
    this.search = params.get('q') ?? '';
    this.selectedCategory = (params.get('category') as MediaCategory | null) ?? '';
    this.selectedFormat = (params.get('format') as MediaFormat | null) ?? '';
    this.loadMedia();
  }

  loadMedia(): void {
    this.loading.set(true);
    this.error.set(false);

    this.mediaService
      .getAll({
        page: this.page(),
        size: this.size,
        search: this.search.trim() || undefined,
        category: this.selectedCategory || undefined,
        format: this.selectedFormat || undefined,
        sort: ['title,asc'],
      })
      .subscribe({
        next: (response) => {
          this.media.set(response.content ?? []);
          this.totalPages.set(response.totalPages);
          this.totalElements.set(response.totalElements);
          this.page.set(response.number);
          this.loading.set(false);
        },
        error: (err) => {
          console.error('Error al cargar el catálogo:', err);
          this.error.set(true);
          this.loading.set(false);
        },
      });
  }

  applyFilters(): void {
    this.page.set(0);
    this.loadMedia();
  }

  resetFilters(): void {
    this.search = '';
    this.selectedCategory = '';
    this.selectedFormat = '';
    this.applyFilters();
  }

  changePage(newPage: number): void {
    if (newPage < 0 || newPage >= this.totalPages()) {
      return;
    }

    this.page.set(newPage);
    this.loadMedia();
  }

  retry(): void {
    this.loadMedia();
  }
}
