import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';

import { Genre, GenreRequest } from '../../../models/genre.model';
import { GenreService } from '../../../services/genre.service';

@Component({
  imports: [FormsModule],
  selector: 'app-admin-genres',
  styleUrl: './admin-genres.page.scss',
  templateUrl: './admin-genres.page.html',
})
export class AdminGenresPage implements OnInit {
  private readonly genreService = inject(GenreService);

  readonly genres = signal<Genre[]>([]);
  readonly loading = signal(true);
  readonly error = signal(false);

  form = {
    id: null as number | null,
    name: '',
    slug: '',
    description: '',
  };
  readonly saving = signal(false);
  readonly message = signal('');
  readonly errorMessage = signal('');

  ngOnInit(): void {
    this.load();
  }

  load(): void {
    this.loading.set(true);
    this.error.set(false);

    this.genreService.getAll().subscribe({
      next: (genres) => {
        this.genres.set(genres);
        this.loading.set(false);
      },
      error: (err) => {
        console.error('Error al cargar los géneros:', err);
        this.error.set(true);
        this.loading.set(false);
      },
    });
  }

  edit(genre: Genre): void {
    this.form = {
      id: genre.id,
      name: genre.name,
      slug: genre.slug,
      description: genre.description ?? '',
    };
    this.message.set('');
    this.errorMessage.set('');
  }

  reset(): void {
    this.form = { id: null, name: '', slug: '', description: '' };
  }

  save(): void {
    this.message.set('');
    this.errorMessage.set('');

    if (!this.form.name.trim()) {
      this.errorMessage.set('El nombre del género es obligatorio.');
      return;
    }

    const payload: GenreRequest = {
      name: this.form.name.trim(),
      slug: this.form.slug.trim() || undefined,
      description: this.form.description.trim() || undefined,
    };

    this.saving.set(true);
    const request$ = this.form.id
      ? this.genreService.update(this.form.id, payload)
      : this.genreService.create(payload);

    request$.subscribe({
      next: () => {
        this.saving.set(false);
        this.message.set('Género guardado correctamente.');
        this.reset();
        this.load();
      },
      error: (err) => {
        console.error('Error al guardar el género:', err);
        this.saving.set(false);
        this.errorMessage.set(err?.error?.message ?? 'No se pudo guardar el género.');
      },
    });
  }

  delete(genre: Genre): void {
    if (!confirm(`¿Eliminar el género «${genre.name}»?`)) {
      return;
    }

    this.genreService.delete(genre.id).subscribe({
      next: () => {
        this.message.set('Género eliminado.');
        if (this.form.id === genre.id) {
          this.reset();
        }
        this.load();
      },
      error: (err) => {
        console.error('Error al eliminar el género:', err);
        this.errorMessage.set(err?.error?.message ?? 'No se pudo eliminar el género.');
      },
    });
  }
}
