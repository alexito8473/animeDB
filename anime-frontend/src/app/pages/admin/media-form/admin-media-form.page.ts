import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';

import { Genre } from '../../../models/genre.model';
import {
  Demographic,
  MediaCategory,
  MediaDetail,
  MediaFormat,
  MediaRequest,
  MediaStatus,
} from '../../../models/media.model';
import { GenreService } from '../../../services/genre.service';
import { MediaService } from '../../../services/media.service';

@Component({
  imports: [FormsModule, RouterLink],
  selector: 'app-admin-media-form',
  styleUrl: './admin-media-form.page.scss',
  templateUrl: './admin-media-form.page.html',
})
export class AdminMediaFormPage implements OnInit {
  private readonly route = inject(ActivatedRoute);
  private readonly router = inject(Router);
  private readonly mediaService = inject(MediaService);
  private readonly genreService = inject(GenreService);

  mediaId: number | null = null;
  media: MediaDetail | null = null;
  readonly genres = signal<Genre[]>([]);
  readonly selectedGenreIds = signal<number[]>([]);

  readonly loading = signal(true);
  readonly saving = signal(false);
  readonly deleting = signal(false);
  readonly error = signal(false);
  readonly message = signal('');
  readonly errorMessage = signal('');

  form = {
    category: 'ANIME' as MediaCategory,
    format: 'SERIES' as MediaFormat,
    title: '',
    originalTitle: '',
    slug: '',
    synopsis: '',
    releaseYear: null as number | null,
    endYear: null as number | null,
    status: 'FINISHED' as MediaStatus,
    demographic: '' as Demographic | '',
    minAge: 0 as number | null,
    durationMinutes: null as number | null,
    episodeDurationMinutes: null as number | null,
    country: '',
    studio: '',
    trailerUrl: '',
    featured: false,
  };

  readonly categories: MediaCategory[] = ['ANIME', 'CARTOON', 'LIVE_ACTION', 'OTHER'];
  readonly formats: MediaFormat[] = ['SERIES', 'MOVIE', 'OVA', 'ONA', 'SPECIAL', 'SHORT'];
  readonly statuses: MediaStatus[] = ['ONGOING', 'FINISHED', 'UPCOMING', 'CANCELLED'];
  readonly demographics: Demographic[] = [
    'SHOUNEN',
    'SEINEN',
    'SHOJO',
    'JOSEI',
    'KODOMO',
    'NONE',
  ];
  readonly ages = [0, 7, 13, 16, 18];

  get isEdit(): boolean {
    return this.mediaId !== null;
  }

  ngOnInit(): void {
    const id = Number(this.route.snapshot.paramMap.get('id'));

    if (id > 0) {
      this.mediaId = id;
    }

    this.loadGenres();
    if (this.mediaId) {
      this.loadMedia(this.mediaId);
    } else {
      this.loading.set(false);
    }
  }

  loadGenres(): void {
    this.genreService.getAll().subscribe({
      next: (genres) => this.genres.set(genres),
      error: (err) => {
        console.error('Error al cargar los géneros:', err);
        this.errorMessage.set('No se pudieron cargar los géneros.');
      },
    });
  }

  loadMedia(id: number): void {
    this.loading.set(true);
    this.error.set(false);

    this.mediaService.getById(id).subscribe({
      next: (media) => {
        this.media = media;
        this.form = {
          category: media.category,
          format: media.format,
          title: media.title,
          originalTitle: media.originalTitle ?? '',
          slug: media.slug,
          synopsis: media.synopsis ?? '',
          releaseYear: media.releaseYear ?? null,
          endYear: media.endYear ?? null,
          status: media.status,
          demographic: media.demographic ?? '',
          minAge: media.minAge ?? 0,
          durationMinutes: media.durationMinutes ?? null,
          episodeDurationMinutes: media.episodeDurationMinutes ?? null,
          country: media.country ?? '',
          studio: media.studio ?? '',
          trailerUrl: media.trailerUrl ?? '',
          featured: media.featured,
        };
        this.selectedGenreIds.set(media.genres.map((genre) => genre.id));
        this.loading.set(false);
      },
      error: (err) => {
        console.error('Error al cargar el medio:', err);
        this.error.set(true);
        this.loading.set(false);
      },
    });
  }

  toggleGenre(id: number, event: Event): void {
    const checked = (event.target as HTMLInputElement).checked;
    this.selectedGenreIds.update((ids) =>
      checked ? [...ids, id] : ids.filter((genreId) => genreId !== id),
    );
  }

  save(): void {
    this.message.set('');
    this.errorMessage.set('');

    if (!this.form.title.trim()) {
      this.errorMessage.set('El título es obligatorio.');
      return;
    }

    const payload: MediaRequest = {
      category: this.form.category,
      format: this.form.format,
      title: this.form.title.trim(),
      originalTitle: this.clean(this.form.originalTitle),
      slug: this.clean(this.form.slug),
      synopsis: this.clean(this.form.synopsis),
      releaseYear: this.numberOrUndefined(this.form.releaseYear),
      endYear: this.numberOrUndefined(this.form.endYear),
      status: this.form.status,
      demographic: this.form.demographic || undefined,
      minAge: this.numberOrUndefined(this.form.minAge),
      durationMinutes: this.numberOrUndefined(this.form.durationMinutes),
      episodeDurationMinutes: this.numberOrUndefined(this.form.episodeDurationMinutes),
      country: this.clean(this.form.country),
      studio: this.clean(this.form.studio),
      trailerUrl: this.clean(this.form.trailerUrl),
      featured: this.form.featured,
      genreIds: this.selectedGenreIds(),
    };

    this.saving.set(true);
    const request$ = this.mediaId
      ? this.mediaService.update(this.mediaId, payload)
      : this.mediaService.create(payload);

    request$.subscribe({
      next: (media) => {
        this.saving.set(false);

        if (!this.mediaId) {
          this.router.navigate(['/admin/media', media.id]);
          return;
        }

        this.form.slug = media.slug;
        this.message.set('Los datos del medio se han guardado.');
      },
      error: (err) => {
        console.error('Error al guardar el medio:', err);
        this.saving.set(false);
        this.errorMessage.set(err?.error?.message ?? 'No se pudo guardar el medio.');
      },
    });
  }

  deleteMedia(): void {
    if (!this.mediaId || !confirm('¿Eliminar este medio y todo su contenido asociado?')) {
      return;
    }

    this.deleting.set(true);
    this.mediaService.delete(this.mediaId).subscribe({
      next: () => this.router.navigate(['/admin/media']),
      error: (err) => {
        console.error('Error al eliminar el medio:', err);
        this.deleting.set(false);
        this.errorMessage.set(err?.error?.message ?? 'No se pudo eliminar el medio.');
      },
    });
  }

  private clean(value: string): string | undefined {
    const trimmed = value?.trim();
    return trimmed ? trimmed : undefined;
  }

  private numberOrUndefined(value: number | null): number | undefined {
    return value === null || value === undefined || Number.isNaN(value)
      ? undefined
      : value;
  }
}
