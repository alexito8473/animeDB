import { isPlatformBrowser } from '@angular/common';
import { inject, Injectable, PLATFORM_ID } from '@angular/core';

interface AnimeDbRuntimeConfig {
  apiBaseUrl?: string;
}

@Injectable({
  providedIn: 'root',
})
export class ApiService {
  private readonly platformId = inject(PLATFORM_ID);
  private readonly baseUrl = this.resolveBaseUrl();

  getBaseUrl(): string {
    return this.baseUrl;
  }

  /**
   * Convierte una URL relativa devuelta por el backend en una URL absoluta
   * cuando la API vive en otro origen. Si la API es relativa, se mantiene tal cual.
   */
  resolve(path?: string | null): string | undefined {
    if (!path) {
      return undefined;
    }
    if (/^https?:\/\//i.test(path)) {
      return path;
    }
    if (!path.startsWith('/')) {
      return path;
    }

    const origin = this.getOrigin();
    return origin ? `${origin}${path}` : path;
  }

  private getOrigin(): string {
    if (!/^https?:\/\//i.test(this.baseUrl)) {
      return '';
    }

    try {
      return new URL(this.baseUrl).origin;
    } catch {
      return '';
    }
  }

  private resolveBaseUrl(): string {
    if (isPlatformBrowser(this.platformId)) {
      const runtime = globalThis as { __ANIMEDB_CONFIG__?: AnimeDbRuntimeConfig };
      return this.normalize(runtime.__ANIMEDB_CONFIG__?.apiBaseUrl) ?? '/api';
    }

    // En SSR las peticiones necesitan una URL absoluta. En desarrollo el backend
    // suele estar en localhost:8080; en Docker se configura con SSR_API_BASE_URL.
    const runtime = globalThis as {
      process?: { env?: Record<string, string | undefined> };
    };
    return this.normalize(runtime.process?.env?.['SSR_API_BASE_URL']) ?? 'http://127.0.0.1:8080/api';
  }

  private normalize(value?: string | null): string | undefined {
    const trimmed = value?.trim();
    if (!trimmed) {
      return undefined;
    }
    return trimmed.replace(/\/+$/, '') || '/';
  }
}
