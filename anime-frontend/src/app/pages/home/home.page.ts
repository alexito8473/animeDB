import { isPlatformBrowser } from '@angular/common';
import {
  ChangeDetectionStrategy,
  Component,
  computed,
  DestroyRef,
  inject,
  Injector,
  OnInit,
  PLATFORM_ID,
  signal,
} from '@angular/core';
import { takeUntilDestroyed, toObservable } from '@angular/core/rxjs-interop';
import { Params } from '@angular/router';
import { catchError, forkJoin, map, of, switchMap } from 'rxjs';

import { CatalogShortcuts } from '../../components/catalog-shortcuts/catalog-shortcuts';
import { ContinueWatchingRow } from '../../components/continue-watching-row/continue-watching-row';
import { FeaturedHero } from '../../components/featured-hero/featured-hero';
import { HomeSkeleton } from '../../components/home-skeleton/home-skeleton';
import { LatestEpisodesRow } from '../../components/latest-episodes-row/latest-episodes-row';
import { LatestSeasonsRow } from '../../components/latest-seasons-row/latest-seasons-row';
import { MediaRow } from '../../components/media-row/media-row';
import { UpcomingReleasesRow } from '../../components/upcoming-releases-row/upcoming-releases-row';
import { WatchProgress } from '../../models/account.model';
import { CatalogStats, HomeFeed } from '../../models/home.model';
import { MediaDetail, MediaSummary } from '../../models/media.model';
import { AccountService } from '../../services/account.service';
import { ApiService } from '../../services/api.service';
import { HomeService } from '../../services/home.service';
import { MediaService } from '../../services/media.service';
import { SeoService } from '../../services/seo.service';

@Component({
  imports: [
    CatalogShortcuts,
    ContinueWatchingRow,
    FeaturedHero,
    HomeSkeleton,
    LatestEpisodesRow,
    LatestSeasonsRow,
    MediaRow,
    UpcomingReleasesRow,
  ],
  selector: 'app-home',
  styleUrl: './home.page.scss',
  templateUrl: './home.page.html',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class HomePage implements OnInit {
  private readonly mediaService = inject(MediaService);
  private readonly homeService = inject(HomeService);
  private readonly account = inject(AccountService);
  private readonly api = inject(ApiService);
  private readonly seo = inject(SeoService);
  private readonly platformId = inject(PLATFORM_ID);
  private readonly injector = inject(Injector);
  private readonly destroyRef = inject(DestroyRef);

  readonly home = signal<HomeFeed | null>(null);
  readonly media = signal<MediaSummary[]>([]);
  readonly hero = signal<MediaDetail | null>(null);
  readonly continueWatching = signal<WatchProgress[]>([]);
  readonly loading = signal(true);
  readonly error = signal(false);

  readonly authenticated = this.account.authenticated;

  readonly animeQueryParams: Params = { category: 'ANIME' };
  readonly movieQueryParams: Params = { format: 'MOVIE' };
  readonly seriesQueryParams: Params = { format: 'SERIES' };

  readonly recent = computed(() => this.home()?.recent ?? []);
  readonly latestSeasons = computed(() => this.home()?.latestSeasons ?? []);
  readonly latestEpisodes = computed(() => this.home()?.latestEpisodes ?? []);
  readonly upcoming = computed(() => this.home()?.upcoming ?? []);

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

  readonly stats = computed<CatalogStats>(() => {
    const fromServer = this.home()?.stats;
    if (fromServer) {
      return fromServer;
    }
    return {
      total: this.media().length,
      anime: this.anime().length,
      series: this.series().length,
      movies: this.movies().length,
      others: this.otherMedia().length,
    };
  });

  readonly empty = computed(
    () =>
      this.recent().length === 0 &&
      this.latestSeasons().length === 0 &&
      this.latestEpisodes().length === 0 &&
      this.upcoming().length === 0 &&
      this.media().length === 0,
  );

  ngOnInit(): void {
    this.updateSeo(null);
    this.loadMedia();
    this.setupContinueWatching();
  }

  loadMedia(): void {
    this.loading.set(true);
    this.error.set(false);

    forkJoin({
      home: this.homeService.getHome(12),
      media: this.mediaService
        .getAll({
          page: 0,
          size: 30,
          sort: ['featured,desc', 'releaseYear,desc', 'title,asc'],
        })
        .pipe(catchError(() => of(null))),
      featured: this.mediaService.getFeatured(6).pipe(catchError(() => of([]))),
    })
      .pipe(
        switchMap(({ home, media, featured }) => {
          const items = media?.content ?? [];
          const heroSummary = featured[0] ?? items[0] ?? home.recent?.[0] ?? null;
          const hero$ = heroSummary
            ? this.mediaService
                .getBySlug(heroSummary.slug)
                .pipe(catchError(() => of(null)))
            : of(null);

          return hero$.pipe(map((hero) => ({ home, items, hero })));
        }),
        takeUntilDestroyed(this.destroyRef),
      )
      .subscribe({
        next: ({ home, items, hero }) => {
          this.home.set(home);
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

  private setupContinueWatching(): void {
    if (!isPlatformBrowser(this.platformId)) {
      return;
    }

    this.account
      .ensureSession()
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe();

    toObservable(this.account.session, { injector: this.injector })
      .pipe(
        switchMap((session) =>
          session
            ? this.account
                .continueWatching(12)
                .pipe(catchError(() => of([] as WatchProgress[])))
            : of([] as WatchProgress[]),
        ),
        takeUntilDestroyed(this.destroyRef),
      )
      .subscribe((items) => this.continueWatching.set(items));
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
