import {
  ChangeDetectionStrategy,
  Component,
  computed,
  DestroyRef,
  inject,
  OnInit,
  signal,
} from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { Params } from '@angular/router';
import { catchError, forkJoin, map, of, switchMap } from 'rxjs';

import { CatalogShortcuts } from '../../components/catalog-shortcuts/catalog-shortcuts';
import { FeaturedHero } from '../../components/featured-hero/featured-hero';
import { HomeSkeleton } from '../../components/home-skeleton/home-skeleton';
import { MediaRow } from '../../components/media-row/media-row';
import { MediaDetail, MediaSummary } from '../../models/media.model';
import { ApiService } from '../../services/api.service';
import { MediaService } from '../../services/media.service';
import { SeoService } from '../../services/seo.service';

@Component({
  imports: [CatalogShortcuts, FeaturedHero, HomeSkeleton, MediaRow],
  selector: 'app-home',
  styleUrl: './home.page.scss',
  templateUrl: './home.page.html',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class HomePage implements OnInit {
  private readonly mediaService = inject(MediaService);
  private readonly api = inject(ApiService);
  private readonly seo = inject(SeoService);
  private readonly destroyRef = inject(DestroyRef);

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
    this.updateSeo(null);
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
        takeUntilDestroyed(this.destroyRef),
      )
      .subscribe({
        next: ({ items, hero }) => {
          this.media.set(items);
          this.hero.set(hero);
          this.loading.set(false);
          this.updateSeo(hero);
        },
        error: (err) => {
          console.error('Error al cargar el catálogo:', err);
          this.error.set(true);
          this.loading.set(false);
        },
      });
  }

  private updateSeo(hero: MediaDetail | null): void {
    const description = hero
      ? `${hero.title} y mucho más en AnimeDB: explora anime, series, películas, OVAs y ONAs, guarda tus favoritos y continúa donde lo dejaste.`
      : 'Explora anime, series, películas, OVAs y ONAs en AnimeDB. Guarda tus favoritos, continúa donde lo dejaste y descubre nuevas recomendaciones.';
    const backdrop = hero ? this.api.resolve(hero.backdropUrl ?? hero.posterUrl) : undefined;

    this.seo.setPage({
      title: 'AnimeDB · Anime, series y películas en streaming',
      description,
      path: '/',
      image: backdrop ? this.seo.absoluteUrl(backdrop) : null,
      type: 'website',
      jsonLd: {
        '@context': 'https://schema.org',
        '@type': 'WebSite',
        name: 'AnimeDB',
        url: this.seo.absoluteUrl('/'),
        description,
        potentialAction: {
          '@type': 'SearchAction',
          target: `${this.seo.absoluteUrl('/search')}?q={search_term_string}`,
          'query-input': 'required name=search_term_string',
        },
      },
    });
  }
}
