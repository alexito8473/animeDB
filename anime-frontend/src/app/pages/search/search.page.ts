import { Component, inject, OnInit } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, RouterLink } from '@angular/router';

import { MediaCard } from '../../components/media-card/media-card';
import { MediaCategory, MediaFormat, MediaSummary } from '../../models/media.model';
import { MediaService } from '../../services/media.service';

@Component({
  imports: [FormsModule, MediaCard],
  selector: 'app-search',
  styleUrl: './search.page.scss',
  templateUrl: './search.page.html',
})
export class SearchPage implements OnInit {
  private readonly mediaService = inject(MediaService);
  private readonly route = inject(ActivatedRoute);

  query = '';
  selectedCategory: MediaCategory | '' = '';
  selectedFormat: MediaFormat | '' = '';
  results: MediaSummary[] = [];

  loading = false;
  error = false;
  searched = false;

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
    this.route.queryParamMap.subscribe((params) => {
      const query = params.get('q');

      if (query !== null) {
        this.query = query;
        this.searchMedia();
      }
    });
  }

  searchMedia(): void {
    const term = this.query.trim();

    if (!term && !this.selectedCategory && !this.selectedFormat) {
      this.results = [];
      this.searched = false;
      this.error = false;
      return;
    }

    this.loading = true;
    this.error = false;
    this.searched = true;

    this.mediaService
      .getAll({
        search: term || undefined,
        category: this.selectedCategory || undefined,
        format: this.selectedFormat || undefined,
        page: 0,
        size: 50,
        sort: ['title,asc'],
      })
      .subscribe({
        next: (response) => {
          this.results = response.content ?? [];
          this.loading = false;
        },
        error: (err) => {
          console.error('Error al buscar medios:', err);
          this.results = [];
          this.error = true;
          this.loading = false;
        },
      });
  }

  clearSearch(): void {
    this.query = '';
    this.selectedCategory = '';
    this.selectedFormat = '';
    this.results = [];
    this.searched = false;
    this.error = false;
  }
}
