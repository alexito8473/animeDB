import { Component, effect, inject, input, output, signal } from '@angular/core';

import { StorageEntry } from '../../models/storage.model';
import { StorageService } from '../../services/storage.service';

@Component({
  selector: 'app-storage-picker',
  styleUrl: './storage-picker.scss',
  templateUrl: './storage-picker.html',
})
export class StoragePickerComponent {
  private readonly storageService = inject(StorageService);

  readonly visible = input(false);
  readonly title = input('Seleccionar archivo');
  readonly extensions = input(['mp4', 'webm', 'mkv', 'm4v', 'mov', 'ogv']);
  readonly visibleChange = output<boolean>();
  readonly selected = output<string>();

  readonly path = signal('');
  readonly entries = signal<StorageEntry[]>([]);
  readonly loading = signal(false);
  readonly error = signal('');

  constructor() {
    effect(() => {
      if (this.visible()) {
        this.load('');
      }
    });
  }

  load(path: string): void {
    this.loading.set(true);
    this.error.set('');

    this.storageService.list(path).subscribe({
      next: (entries) => {
        this.path.set(path);
        this.entries.set(entries);
        this.loading.set(false);
      },
      error: (err) => {
        console.error('Error al listar archivos:', err);
        this.error.set(err?.error?.message ?? 'No se pudo abrir la carpeta.');
        this.loading.set(false);
      },
    });
  }

  goTo(entry: StorageEntry): void {
    if (entry.directory) {
      this.load(entry.path);
      return;
    }

    this.selected.emit(entry.path);
    this.close();
  }

  goToPath(path: string): void {
    this.load(path);
  }

  close(): void {
    this.visibleChange.emit(false);
  }

  isVisible(entry: StorageEntry): boolean {
    if (entry.directory) {
      return true;
    }

    const dot = entry.name.lastIndexOf('.');
    const extension = dot < 0 ? '' : entry.name.substring(dot + 1).toLowerCase();
    return this.extensions().includes(extension);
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
}
