import { Injectable, signal } from '@angular/core';

export type ToastKind = 'error' | 'success' | 'info';

export interface ToastMessage {
  id: number;
  message: string;
  kind: ToastKind;
}

const MAX_VISIBLE = 4;

/**
 * Cola ligera de avisos globales. Los componentes pueden usarla para
 * confirmaciones y el interceptor de errores la utiliza para mostrar fallos
 * de red o del servidor sin duplicar el mismo mensaje.
 */
@Injectable({
  providedIn: 'root',
})
export class ToastService {
  private nextId = 0;
  private readonly items = signal<ToastMessage[]>([]);

  readonly toasts = this.items.asReadonly();

  show(message: string, kind: ToastKind = 'info', durationMs = 5000): number {
    const text = message.trim();
    if (!text) {
      return 0;
    }

    const existing = this.items().find(
      (toast) => toast.message === text && toast.kind === kind,
    );
    if (existing) {
      return existing.id;
    }

    const id = ++this.nextId;
    this.items.update((list) => [...list.slice(-(MAX_VISIBLE - 1)), { id, message: text, kind }]);

    if (durationMs > 0) {
      globalThis.setTimeout(() => this.dismiss(id), durationMs);
    }
    return id;
  }

  error(message: string, durationMs = 6500): number {
    return this.show(message, 'error', durationMs);
  }

  success(message: string, durationMs = 4000): number {
    return this.show(message, 'success', durationMs);
  }

  info(message: string, durationMs = 4500): number {
    return this.show(message, 'info', durationMs);
  }

  dismiss(id: number): void {
    this.items.update((list) => list.filter((toast) => toast.id !== id));
  }

  clear(): void {
    this.items.set([]);
  }
}
