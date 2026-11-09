import { Component, inject, OnInit } from '@angular/core';
import { ActivatedRoute, RouterLink } from '@angular/router';
import { MediaService } from '../../../services/media.service';
import { SeasonService } from '../../../services/season.service';
import { MediaDetail } from '../../../models/media.model';
import { Season } from '../../../models/season.model';
import { catchError, of, switchMap } from 'rxjs';

@Component({
  imports: [RouterLink],
  selector: 'app-detail',
  styleUrl: './detail.page.scss',
  templateUrl: './detail.page.html',
})
export class DetailPage implements OnInit {
  private readonly route = inject(ActivatedRoute);
  private readonly mediaService = inject(MediaService);

  media: MediaDetail | null = null;
  seasons: Season[] = [];

  loading = true;
  error = false;
  seasonsError = false;

  ngOnInit(): void {
    this.route.paramMap
      .pipe(
        switchMap((params) => {
          const slug = params.get('slug');

          if (!slug) {
            this.error = true;
            this.loading = false;
            return of(null);
          }

          this.loading = true;
          this.error = false;
          this.seasonsError = false;
          this.media = null;
          this.seasons = [];

          return this.mediaService.getBySlug(slug).pipe(
            catchError((err) => {
              console.error('Error al cargar el medio:', err);
              this.error = true;
              this.loading = false;
              return of(null);
            }),
          );
        }),
        switchMap((media) => {
          if (!media) {
            return of({ media: null, seasons: [] as Season[] });
          }

          this.media = media;
          this.loading = false;

          return this.mediaService.getSeasons(media.id).pipe(
            catchError((err) => {
              console.error('Error al cargar las temporadas:', err);
              this.seasonsError = true;
              return of([] as Season[]);
            }),
            switchMap((seasons) => of({ media, seasons })),
          );
        }),
      )
      .subscribe((result) => {
        if (result.media) {
          this.media = result.media;
          this.seasons = result.seasons;
        }
      });
  }

  retry(): void {
    const slug = this.route.snapshot.paramMap.get('slug');

    if (!slug) {
      this.error = true;
      return;
    }

    this.loading = true;
    this.error = false;
    this.seasonsError = false;

    this.mediaService.getBySlug(slug).subscribe({
      next: (media) => {
        this.media = media;
        this.loading = false;

        this.mediaService.getSeasons(media.id).subscribe({
          next: (seasons) => {
            this.seasons = seasons ?? [];
          },
          error: (err) => {
            console.error('Error al cargar las temporadas:', err);
            this.seasonsError = true;
          },
        });
      },
      error: (err) => {
        console.error('Error al cargar el medio:', err);
        this.error = true;
        this.loading = false;
      },
    });
  }
}
