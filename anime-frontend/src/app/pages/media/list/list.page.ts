import {
  ChangeDetectionStrategy,
  Component,
  DestroyRef,
  inject,
  OnInit,
  signal,
} from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, ParamMap, Router, RouterLink } from '@angular/router';
import { catchError, distinctUntilChanged, map, merge, of, Subject, switchMap, tap } from 'rxjs';

import { MediaCard } from '../../../components/media-card/media-card';
import {
  MediaCategory,
  MediaFormat,
  MediaSummary,
} from '../../../models/media.model';
import { MediaService } from '../../../services/media.service';
import { SeoService } from '../../../services/seo.service';

const CATEGORIES: MediaCategory[] = ['ANIME', 'CARTOON', 'LIVE_ACTION', 'OTHER'];
const FORMATS: MediaFormat[] = ['SERIES', 'MOVIE', 'OVA', 'ONA', 'SPECIAL', 'SHORT'];

interface ListQueryState {
  q: string;
  category: MediaCategory | '';
  format: MediaFormat | '';
  page: number;
}

const CATEGORY_NAMES: Record<MediaCategory, string> = {
  ANIME: 'Anime',
  CARTOON: 'Caricaturas',
  LIVE_ACTION: 'Acción real',
  OTHER: 'Otros',
};

const FORMAT_NAMES: Record<MediaFormat, string> = {
  SERIES: 'Series',
  MOVIE: 'Películas',
  OVA: 'OVAs',
  ONA: 'ONAs',
  SPECIAL: 'Especiales',
  SHORT: 'Cortos',
};

@Component({
  imports: [FormsModule, MediaCard, RouterLink],
  selector: 'app-list',
  styleUrl: './list.page.scss',
  templateUrl: './list.page.html',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class ListPage implements OnInit {
  private readonly mediaService = inject(MediaService);
  private readonly route = inject(ActivatedRoute);
  private readonly router = inject(Router);
  private readonly seo = inject(SeoService);
  private readonly destroyRef = inject(DestroyRef);

  private readonly reload$ = new Subject<void>();

  readonly media = signal<MediaSummary[]>([]);
  readonly loading = signal(true);
  readonly error = signal(false);

  search = '';
  selectedCategory: MediaCategory | '' = '';
  selectedFormat: MediaFormat | '' = '';
  readonly page = signal(0);
  readonly size = 12;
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
    merge(
      this.route.queryParamMap,
      this.reload$.pipe(map(() => this.route.snapshot.queryParamMap)),
    )
      .pipe(
        map((params) => this.parseParams(params)),
        distinctUntilChanged(
          (previous, current) =>
            previous.q === current.q &&
            previous.category === current.category &&
            previous.format === current.format &&
            previous.page === current.page,
        ),
        tap((state) => this.syncForm(state)),
        switchMap((state) => {
          this.loading.set(true);
          this.error.set(false);
          this.updateSeo(state);

          return this.mediaService
            .getAll({
              page: state.page,
              size: this.size,
              search: state.q || undefined,
              category: state.category || undefined,
              format: state.format || undefined,
              sort: ['title,asc'],
            })
            .pipe(
              map((response) => ({ response, failed: false as const })),
              catchError((err) => {
                console.error('Error al cargar el catálogo:', err);
                return of({ response: null, failed: true as const });
              }),
            );
        }),
        takeUntilDestroyed(this.destroyRef),
      )
      .subscribe(({ response, failed }) => {
        if (failed || !response) {
          this.error.set(true);
          this.loading.set(false);
          return;
        }

        this.media.set(response.content ?? []);
        this.totalPages.set(response.totalPages);
        this.totalElements.set(response.totalElements);
        this.page.set(response.number);
        this.loading.set(false);
      });
  }

  applyFilters(): void {
    void this.router.navigate(['/media'], {
      queryParams: {
        q: this.search.trim() || null,
        category: this.selectedCategory || null,
        format: this.selectedFormat || null,
      },
    });
  }

  resetFilters(): void {
    this.search = '';
    this.selectedCategory = '';
    this.selectedFormat = '';
    void this.router.navigate(['/media']);
  }

  changePage(newPage: number): void {
    if (newPage < 0 || newPage >= this.totalPages()) {
      return;
    }

    const state = this.parseParams(this.route.snapshot.queryParamMap);
    void this.router.navigate(['/media'], {
      queryParams: {
        q: state.q || null,
        category: state.category || null,
        format: state.format || null,
        page: newPage > 0 ? newPage : null,
      },
    });
  }

  retry(): void {
    this.reload$.next();
  }

  private parseParams(params: ParamMap): ListQueryState {
    const rawCategory = params.get('category') as MediaCategory | null;
    const rawFormat = params.get('format') as MediaFormat | null;
    const rawPage = Number(params.get('page') ?? 0);

    return {
      q: (params.get('q') ?? '').trim(),
      category:
        rawCategory && CATEGORIES.includes(rawCategory) ? rawCategory : '',
      format: rawFormat && FORMATS.includes(rawFormat) ? rawFormat : '',
      page: Number.isFinite(rawPage) && rawPage > 0 ? Math.floor(rawPage) : 0,
    };
  }

  private syncForm(state: ListQueryState): void {
    this.search = state.q;
    this.selectedCategory = state.category;
    this.selectedFormat = state.format;
    this.page.set(state.page);
  }

  private updateSeo(state: ListQueryState): void {
    const labels: string[] = [];
    if (state.format) {
      labels.push(FORMAT_NAMES[state.format]);
    }
    if (state.category) {
      labels.push(CATEGORY_NAMES[state.category]);
    }
    if (state.q) {
      labels.push(`Búsqueda: ${state.q}`);
    }

    const scope = labels.length ? labels.join(' · ') : 'Catálogo completo';
    const description = labels.length
      ? `${scope} en AnimeDB. Explora sinopsis, temporadas, episodios y disponibilidad en streaming.`
      : 'Explora todo el catálogo de AnimeDB: anime, series, películas, OVAs, ONAs y especiales con sus fichas completas.';

    const canonicalParams = new URLSearchParams();
    if (state.category) {
      canonicalParams.set('category', state.category);
    }
    if (state.format) {
      canonicalParams.set('format', state.format);
    }
    const query = canonicalParams.toString();
    const path = query ? `/media?${query}` : '/media';

    this.seo.setPage({
      title: `${scope} | AnimeDB`,
      description,
      path,
      type: 'website',
    });
  }
}
