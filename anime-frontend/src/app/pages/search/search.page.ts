import { Component, inject, OnInit } from '@angular/core';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { MediaService } from '../../services/media.service';
import { MediaSummary, MediaType } from '../../models/media.model';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';

@Component({
  imports: [CommonModule, FormsModule, RouterLink],
  selector: 'app-search',
  styleUrl: './search.page.scss',
  templateUrl: './search.page.html',
})
export class SearchPage implements OnInit {
  private readonly mediaService = inject(MediaService);
  private readonly route = inject(ActivatedRoute);

  query = '';
  selectedType: MediaType | '' = '';
  results: MediaSummary[] = [];

  loading = false;
  error = false;
  searched = false;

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

    if (!term && !this.selectedType) {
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
        type: this.selectedType || undefined,
        page: 0,
        size: 50,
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
    this.selectedType = '';
    this.results = [];
    this.searched = false;
    this.error = false;
  }

  getTypeLabel(type: MediaType): string {
    const labels: Record<MediaType, string> = {
      ANIME: 'Anime',
      MOVIE: 'Película',
      SERIES: 'Serie',
      OVA: 'OVA',
      SPECIAL: 'Especial',
    };

    return labels[type] ?? type;
  }
}
