import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';

import { StorageEntry } from '../../../models/storage.model';
import { StorageService } from '../../../services/storage.service';

@Component({
  imports: [FormsModule],
  selector: 'app-admin-files',
  styleUrl: './admin-files.page.scss',
  templateUrl: './admin-files.page.html',
})
export class AdminFilesPage implements OnInit {
  private readonly storageService = inject(StorageService);

  readonly path = signal('');
  readonly entries = signal<StorageEntry[]>([]);
  readonly loading = signal(true);
  readonly error = signal(false);

  folderName = '';
  readonly creating = signal(false);

  uploadFile: File | null = null;
  overwrite = false;
  readonly uploading = signal(false);

  readonly message = signal('');
  readonly errorMessage = signal('');

  ngOnInit(): void {
    this.load('');
  }

  load(path: string): void {
    this.loading.set(true);
    this.error.set(false);

    this.storageService.list(path).subscribe({
      next: (entries) => {
        this.entries.set(entries);
        this.path.set(path);
        this.loading.set(false);
      },
      error: (err) => {
        console.error('Error al listar los archivos:', err);
        this.error.set(true);
        this.loading.set(false);
        this.errorMessage.set(err?.error?.message ?? 'No se pudo abrir la carpeta.');
      },
    });
  }

  open(entry: StorageEntry): void {
    if (entry.directory) {
      this.load(entry.path);
    }
  }

  goToPath(path: string): void {
    this.load(path);
  }

  breadcrumbs(): { label: string; path: string }[] {
    const crumbs = [{ label: 'Medios', path: '' }];
    const currentPath = this.path();
    if (!currentPath) {
      return crumbs;
    }

    const parts = currentPath.split('/').filter(Boolean);
    let current = '';
    for (const part of parts) {
      current = current ? `${current}/${part}` : part;
      crumbs.push({ label: part, path: current });
    }
    return crumbs;
  }

  createFolder(): void {
    this.message.set('');
    this.errorMessage.set('');

    const name = this.folderName.trim().replace(/[\\/]+/g, '-');
    if (!name) {
      this.errorMessage.set('Escribe un nombre para la carpeta.');
      return;
    }

    const target = this.path() ? `${this.path()}/${name}` : name;
    this.creating.set(true);
    this.storageService.createFolder(target).subscribe({
      next: () => {
        this.creating.set(false);
        this.folderName = '';
        this.message.set('Carpeta creada.');
        this.load(this.path());
      },
      error: (err) => {
        console.error('Error al crear la carpeta:', err);
        this.creating.set(false);
        this.errorMessage.set(err?.error?.message ?? 'No se pudo crear la carpeta.');
      },
    });
  }

  onFileSelected(event: Event): void {
    const input = event.target as HTMLInputElement;
    this.uploadFile = input.files?.[0] ?? null;
  }

  upload(): void {
    this.message.set('');
    this.errorMessage.set('');

    if (!this.uploadFile) {
      this.errorMessage.set('Selecciona un archivo de vídeo o subtítulo.');
      return;
    }

    this.uploading.set(true);
    this.storageService.upload(this.path(), this.uploadFile, this.overwrite).subscribe({
      next: () => {
        this.uploading.set(false);
        this.uploadFile = null;
        this.message.set('Archivo subido correctamente.');
        this.load(this.path());
      },
      error: (err) => {
        console.error('Error al subir el archivo:', err);
        this.uploading.set(false);
        this.errorMessage.set(err?.error?.message ?? 'No se pudo subir el archivo.');
      },
    });
  }

  remove(entry: StorageEntry): void {
    if (!confirm(`¿Eliminar «${entry.name}»${entry.directory ? ' y su contenido' : ''}?`)) {
      return;
    }

    this.storageService.delete(entry.path).subscribe({
      next: () => {
        this.message.set('Elemento eliminado.');
        this.load(this.path());
      },
      error: (err) => {
        console.error('Error al eliminar el archivo:', err);
        this.errorMessage.set(err?.error?.message ?? 'No se pudo eliminar el elemento.');
      },
    });
  }

  extension(entry: StorageEntry): string {
    if (entry.directory) {
      return 'Carpeta';
    }
    const dot = entry.name.lastIndexOf('.');
    return dot >= 0 ? entry.name.substring(dot + 1).toUpperCase() : 'Archivo';
  }

  formatSize(bytes: number): string {
    if (!bytes) {
      return '—';
    }

    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    let value = bytes;
    let index = 0;
    while (value >= 1024 && index < units.length - 1) {
      value /= 1024;
      index++;
    }
    return `${value.toFixed(index === 0 ? 0 : 1)} ${units[index]}`;
  }

  formatDate(value?: string | null): string {
    if (!value) {
      return '—';
    }
    const date = new Date(value);
    if (Number.isNaN(date.getTime())) {
      return '—';
    }
    return new Intl.DateTimeFormat('es-ES', {
      dateStyle: 'short',
      timeStyle: 'short',
    }).format(date);
  }
}
