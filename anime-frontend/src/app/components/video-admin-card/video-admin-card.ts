import { Component, inject, input, output, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';

import { Subtitle, VideoSource } from '../../models/video.model';
import { ApiService } from '../../services/api.service';
import { VideoService } from '../../services/video.service';

@Component({
  imports: [FormsModule],
  selector: 'app-video-admin-card',
  styleUrl: './video-admin-card.scss',
  templateUrl: './video-admin-card.html',
})
export class VideoAdminCard {
  private readonly videoService = inject(VideoService);
  private readonly api = inject(ApiService);

  readonly video = input.required<VideoSource>();
  readonly showDelete = input(true);
  readonly changed = output<void>();

  subtitleFile: File | null = null;
  languageCode = 'es';
  subtitleLabel = 'Español';
  defaultSubtitle = false;

  readonly uploading = signal(false);
  readonly deleting = signal(false);
  readonly message = signal('');
  readonly error = signal('');

  streamUrl(): string | undefined {
    return this.api.resolve(this.video().streamUrl);
  }

  onSubtitleFileSelected(event: Event): void {
    const input = event.target as HTMLInputElement;
    this.subtitleFile = input.files?.[0] ?? null;
  }

  uploadSubtitle(): void {
    this.message.set('');
    this.error.set('');

    if (!this.subtitleFile) {
      this.error.set('Selecciona un archivo de subtítulos.');
      return;
    }
    if (!this.languageCode.trim()) {
      this.error.set('Indica el código de idioma.');
      return;
    }

    this.uploading.set(true);
    this.videoService
      .uploadSubtitle(
        this.video().id,
        this.subtitleFile,
        this.languageCode.trim(),
        this.subtitleLabel.trim() || undefined,
        this.defaultSubtitle,
      )
      .subscribe({
        next: () => {
          this.uploading.set(false);
          this.subtitleFile = null;
          this.message.set('Subtítulo añadido.');
          this.changed.emit();
        },
        error: (err) => {
          console.error('Error al subir el subtítulo:', err);
          this.uploading.set(false);
          this.error.set(err?.error?.message ?? 'No se pudo subir el subtítulo.');
        },
      });
  }

  deleteSubtitle(subtitle: Subtitle): void {
    if (!confirm(`¿Eliminar el subtítulo «${subtitle.label || subtitle.languageCode}»?`)) {
      return;
    }

    this.videoService.deleteSubtitle(subtitle.id).subscribe({
      next: () => this.changed.emit(),
      error: (err) => {
        console.error('Error al eliminar el subtítulo:', err);
        this.error.set(err?.error?.message ?? 'No se pudo eliminar el subtítulo.');
      },
    });
  }

  deleteVideo(): void {
    if (!confirm('¿Eliminar esta fuente de vídeo y sus subtítulos?')) {
      return;
    }

    this.deleting.set(true);
    this.videoService.delete(this.video().id).subscribe({
      next: () => {
        this.deleting.set(false);
        this.changed.emit();
      },
      error: (err) => {
        console.error('Error al eliminar el vídeo:', err);
        this.deleting.set(false);
        this.error.set(err?.error?.message ?? 'No se pudo eliminar el vídeo.');
      },
    });
  }

  formatBytes(bytes?: number | null): string {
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
