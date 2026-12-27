import { DOCUMENT } from '@angular/common';
import { inject, Injectable, REQUEST } from '@angular/core';
import { Meta, Title } from '@angular/platform-browser';

export interface SeoPageConfig {
  title: string;
  description: string;
  path?: string;
  image?: string | null;
  type?: 'website' | 'video.movie' | 'video.tv_show';
  noindex?: boolean;
  jsonLd?: Record<string, unknown> | null;
}

interface ServerRequestLike {
  url?: string;
  headers?: { get(name: string): string | null };
}

/**
 * Gestiona título, descripción, Open Graph, canonical, robots y JSON-LD tanto
 * en el navegador como durante el renderizado en servidor.
 */
@Injectable({
  providedIn: 'root',
})
export class SeoService {
  private readonly title = inject(Title);
  private readonly meta = inject(Meta);
  private readonly document = inject(DOCUMENT);
  private readonly request = inject(REQUEST, { optional: true }) as ServerRequestLike | null;

  setPage(config: SeoPageConfig): void {
    const title = config.title.trim();
    const description = this.truncate(config.description.replace(/\s+/g, ' ').trim(), 160);
    const canonical = config.path ? this.absoluteUrl(config.path) : null;
    const image = config.image ? this.absoluteUrl(config.image) : null;

    this.title.setTitle(title);
    this.meta.updateTag({ name: 'description', content: description });
    this.meta.updateTag({
      name: 'robots',
      content: config.noindex ? 'noindex, nofollow' : 'index, follow',
    });

    this.meta.updateTag({ property: 'og:site_name', content: 'AnimeDB' });
    this.meta.updateTag({ property: 'og:title', content: title });
    this.meta.updateTag({ property: 'og:description', content: description });
    this.meta.updateTag({ property: 'og:type', content: config.type ?? 'website' });
    this.meta.updateTag({ name: 'twitter:card', content: 'summary_large_image' });
    this.meta.updateTag({ name: 'twitter:title', content: title });
    this.meta.updateTag({ name: 'twitter:description', content: description });

    if (canonical) {
      this.meta.updateTag({ property: 'og:url', content: canonical });
      this.setCanonical(canonical);
    } else {
      this.meta.removeTag("property='og:url'");
      this.setCanonical(null);
    }

    if (image) {
      this.meta.updateTag({ property: 'og:image', content: image });
      this.meta.updateTag({ name: 'twitter:image', content: image });
    } else {
      this.meta.removeTag("property='og:image'");
      this.meta.removeTag("name='twitter:image'");
    }

    this.setJsonLd(config.jsonLd ?? null);
  }

  /** Convierte una ruta relativa en una URL absoluta con el origen actual. */
  absoluteUrl(path: string): string {
    if (/^https?:\/\//i.test(path)) {
      return path;
    }
    const origin = this.resolveOrigin();
    if (!origin) {
      return path;
    }
    try {
      return new URL(path, origin).toString();
    } catch {
      return path;
    }
  }

  private resolveOrigin(): string {
    const view = this.document.defaultView;
    const origin = view?.location?.origin;
    if (origin && origin !== 'null') {
      return origin;
    }

    const request = this.request;
    if (!request?.url) {
      return '';
    }

    try {
      const requestUrl = new URL(request.url);
      const forwardedHost =
        request.headers?.get('x-forwarded-host') ?? request.headers?.get('host');
      const forwardedProto = request.headers?.get('x-forwarded-proto')?.split(',')[0]?.trim();
      if (forwardedHost) {
        return `${forwardedProto || requestUrl.protocol.replace(':', '')}://${forwardedHost}`;
      }
      return requestUrl.origin;
    } catch {
      return '';
    }
  }

  private setCanonical(href: string | null): void {
    let link = this.document.head.querySelector<HTMLLinkElement>("link[rel='canonical']");
    if (!href) {
      link?.remove();
      return;
    }
    if (!link) {
      link = this.document.createElement('link');
      link.setAttribute('rel', 'canonical');
      this.document.head.appendChild(link);
    }
    link.setAttribute('href', href);
  }

  private setJsonLd(data: Record<string, unknown> | null): void {
    const existing = this.document.head.querySelector<HTMLScriptElement>(
      "script[data-seo='jsonld']",
    );
    if (!data) {
      existing?.remove();
      return;
    }
    const script = existing ?? this.document.createElement('script');
    script.type = 'application/ld+json';
    script.setAttribute('data-seo', 'jsonld');
    script.textContent = JSON.stringify(data);
    if (!existing) {
      this.document.head.appendChild(script);
    }
  }

  private truncate(value: string, max: number): string {
    if (value.length <= max) {
      return value;
    }
    return `${value.slice(0, max - 1).trimEnd()}…`;
  }
}
