import { Component, inject, OnInit } from '@angular/core';
import { MediaService } from '../../../services/media.service';
import { MediaSummary, MediaType } from '../../../models/media.model';

@Component({
  imports: [],
  selector: 'app-list',
  styleUrl: './list.page.scss',
  templateUrl: './list.page.html',
})
export class ListPage implements OnInit {
  private readonly mediaService = inject(MediaService);

  media: MediaSummary[] = [];
  loading = true;
  error = false;

  search = '';
  selectedType: MediaType | '' = '';
  page = 0;
  size = 12;
  totalPages = 0;
  totalElements = 0;

  readonly mediaTypes: { label: string; value: MediaType | '' }[] = [
    { label: 'Todos', value: '' },
    { label: 'Anime', value: 'ANIME' },
    { label: 'Películas', value: 'MOVIE' },
    { label: 'Series', value: 'SERIES' },
    { label: 'OVAs', value: 'OVA' },
    { label: 'Especiales', value: 'SPECIAL' },
  ];

  ngOnInit(): void {
    this.loadMedia();
  }

  loadMedia(): void {
    this.loading = true;
    this.error = false;

    this.mediaService
      .getAll({
        page: this.page,
        size: this.size,
        search: this.search.trim() || undefined,
        type: this.selectedType || undefined,
      })
      .subscribe({
        next: (response) => {
          this.media = response.content ?? [];
          this.totalPages = response.totalPages;
          this.totalElements = response.totalElements;
          this.page = response.number;
          this.loading = false;
        },
        error: (err) => {
          console.error('Error al cargar el catálogo:', err);
          this.error = true;
          this.loading = false;
        },
      });
  }

  applyFilters(): void {
    this.page = 0;
    this.loadMedia();
  }

  changePage(newPage: number): void {
    if (newPage < 0 || newPage >= this.totalPages) {
      return;
    }

    this.page = newPage;
    this.loadMedia();
  }

  retry(): void {
    this.loadMedia();
  }
}
