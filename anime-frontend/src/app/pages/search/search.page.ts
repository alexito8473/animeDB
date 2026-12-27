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
import { ActivatedRoute, ParamMap, Router } from '@angular/router';
import { catchError, distinctUntilChanged, map, merge, of, Subject, switchMap, tap } from 'rxjs';

import { MediaCard } from '../../components/media-card/media-card';
import { MediaCategory, MediaFormat, MediaSummary } from '../../models/media.model';
import { MediaService } from '../../services/media.service';
import { SeoService } from '../../services/seo.service';

const CATEGORIES: MediaCategory[] = ['ANIME', 'CARTOON', 'LIVE_ACTION', 'OTHER'];
const FORMATS: MediaFormat[] = ['SERIES', 'MOVIE', 'OVA', 'ONA', 'SPECIAL', 'SHORT'];

interface SearchQueryState {
  q: string;
  category: MediaCategory | '';
  format: MediaFormat | '';
}

@Component({
  imports: [FormsModule, MediaCard],
  selector: 'app-search',
  styleUrl: './search.page.scss',
  templateUrl: './search.page.html',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class SearchPage implements OnInit {
  private readonly mediaService = inject(MediaService);
  private readonly route = inject(ActivatedRoute);
  private readonly router = inject(Router);
  private readonly seo = inject(SeoService);
  private readonly destroyRef = inject(DestroyRef);

  private readonly reload$ = new Subject<void>();

  query = '';
  selectedCategory: MediaCategory | '' = '';
  selectedFormat: MediaFormat | '' = '';
  readonly results = signal<MediaSummary[]>([]);

  readonly loading = signal(false);
  readonly error = signal(false);
  readonly searched = signal(false);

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
            previous.format === current.format,
        ),
        tap((state) => this.syncForm(state)),
        switchMap((state) => {
          this.error.set(false);
          this.updateSeo(state);

          if (!state.q && !state.category && !state.format) {
            this.results.set([]);
            this.searched.set(false);
            this.loading.set(false);
            return of({ response: null, failed: false as const, active: false as const });
          }

          this.loading.set(true);
          this.searched.set(true);

          return this.mediaService
            .getAll({
              search: state.q || undefined,
              category: state.category || undefined,
              format: state.format || undefined,
              page: 0,
              size: 50,
              sort: ['title,asc'],
            })
            .pipe(
              map((response) => ({ response, failed: false as const, active: true as const })),
              catchError((err) => {
                console.error('Error al buscar medios:', err);
                return of({ response: null, failed: true as const, active: true as const });
              }),
            );
        }),
        takeUntilDestroyed(this.destroyRef),
      )
      .subscribe(({ response, failed, active }) => {
        if (!active) {
          return;
        }
        if (failed || !response) {
          this.results.set([]);
          this.error.set(true);
          this.loading.set(false);
          return;
        }
        this.results.set(response.content ?? []);
        this.loading.set(false);
      });
  }

  searchMedia(): void {
    void this.router.navigate(['/search'], {
      queryParams: {
        q: this.query.trim() || null,
        category: this.selectedCategory || null,
        format: this.selectedFormat || null,
      },
    });
  }

  clearSearch(): void {
    this.query = '';
    this.selectedCategory = '';
    this.selectedFormat = '';
    this.results.set([]);
    this.searched.set(false);
    this.error.set(false);
    this.loading.set(false);
    void this.router.navigate(['/search']);
  }

  retry(): void {
    this.reload$.next();
  }

  private parseParams(params: ParamMap): SearchQueryState {
    const rawCategory = params.get('category') as MediaCategory | null;
    const rawFormat = params.get('format') as MediaFormat | null;

    return {
      q: (params.get('q') ?? '').trim(),
      category: rawCategory && CATEGORIES.includes(rawCategory) ? rawCategory : '',
      format: rawFormat && FORMATS.includes(rawFormat) ? rawFormat : '',
    };
  }

  private syncForm(state: SearchQueryState): void {
    this.query = state.q;
    this.selectedCategory = state.category;
    this.selectedFormat = state.format;
  }

  private updateSeo(state: SearchQueryState): void {
    this.seo.setPage({
      title: state.q ? `Resultados para «${state.q}» | AnimeDB` : 'Buscar títulos | AnimeDB',
      description:
        'Busca anime, series, películas, OVAs, ONAs y especiales en el catálogo de AnimeDB.',
      path: '/search',
      noindex: true,
    });
  }
}
