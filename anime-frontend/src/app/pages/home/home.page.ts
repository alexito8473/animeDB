import {
  ChangeDetectionStrategy,
  Component,
  computed,
  inject,
  OnInit,
  signal,
} from '@angular/core';
import { Params } from '@angular/router';
import { catchError, forkJoin, map, of, switchMap } from 'rxjs';

import { CatalogShortcuts } from '../../components/catalog-shortcuts/catalog-shortcuts';
import { FeaturedHero } from '../../components/featured-hero/featured-hero';
import { HomeSkeleton } from '../../components/home-skeleton/home-skeleton';
import { MediaRow } from '../../components/media-row/media-row';
import { MediaDetail, MediaSummary } from '../../models/media.model';
import { MediaService } from '../../services/media.service';

@Component({
  imports: [CatalogShortcuts, FeaturedHero, HomeSkeleton, MediaRow],
  selector: 'app-home',
  styleUrl: './home.page.scss',
  templateUrl: './home.page.html',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class HomePage implements OnInit {
  private readonly mediaService = inject(MediaService);

  readonly media = signal<MediaSummary[]>([]);
  readonly hero = signal<MediaDetail | null>(null);
  readonly loading = signal(true);
  readonly error = signal(false);

  readonly animeQueryParams: Params = { category: 'ANIME' };
  readonly movieQueryParams: Params = { format: 'MOVIE' };
  readonly seriesQueryParams: Params = { format: 'SERIES' };

  readonly anime = computed(() =>
    this.media().filter((item) => item.category === 'ANIME'),
  );

  readonly movies = computed(() =>
    this.media().filter((item) => item.format === 'MOVIE'),
  );

  readonly series = computed(() =>
    this.media().filter(
      (item) => item.format === 'SERIES' && item.category !== 'ANIME',
    ),
  );

  readonly otherMedia = computed(() =>
    this.media().filter((item) =>
      ['OVA', 'ONA', 'SPECIAL', 'SHORT'].includes(item.format),
    ),
  );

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
    })
      .pipe(
        switchMap(({ media, featured }) => {
          const items = media.content ?? [];
          const heroSummary = featured[0] ?? items[0] ?? null;
          const hero$ = heroSummary
            ? this.mediaService
                .getBySlug(heroSummary.slug)
                .pipe(catchError(() => of(null)))
            : of(null);

          return hero$.pipe(map((hero) => ({ items, hero })));
        }),
      )
      .subscribe({
        next: ({ items, hero }) => {
          this.media.set(items);
          this.hero.set(hero);
          this.loading.set(false);
        },
        error: (err) => {
          console.error('Error al cargar el catálogo:', err);
          this.error.set(true);
          this.loading.set(false);
        },
      });
  }
}
