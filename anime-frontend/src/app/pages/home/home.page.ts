import { Component, inject, OnInit } from '@angular/core';
import { RouterLink } from '@angular/router';
import { MediaSummary } from '../../models/media.model';
import { MediaService } from '../../services/media.service';

@Component({
  imports: [RouterLink],
  selector: 'app-home',
  styleUrl: './home.page.scss',
  templateUrl: './home.page.html',
})
export class HomePage implements OnInit {
  private readonly mediaService = inject(MediaService);

  media: MediaSummary[] = [];
  loading = true;
  error = false;

  ngOnInit(): void {
    this.loadMedia();
  }

  loadMedia(): void {
    this.loading = true;
    this.error = false;

    this.mediaService
      .getAll({
        page: 0,
        size: 18,
      })
      .subscribe({
        next: (response) => {
          this.media = response.content ?? [];
          this.loading = false;
        },
        error: (err) => {
          console.error('Error al cargar medios:', err);
          this.error = true;
          this.loading = false;
        },
      });
  }

  loadAgain(): void {
    this.loadMedia();
  }

  get anime(): MediaSummary[] {
    return this.media.filter((item) => item.mediaType === 'ANIME');
  }

  get movies(): MediaSummary[] {
    return this.media.filter((item) => item.mediaType === 'MOVIE');
  }

  get series(): MediaSummary[] {
    return this.media.filter((item) => item.mediaType === 'SERIES');
  }

  get otherMedia(): MediaSummary[] {
    return this.media.filter((item) => item.mediaType === 'OVA' || item.mediaType === 'SPECIAL');
  }
}
