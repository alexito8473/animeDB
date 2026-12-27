import { DOCUMENT } from '@angular/common';
import { TestBed } from '@angular/core/testing';
import { Meta, Title } from '@angular/platform-browser';

import { SeoService } from './seo.service';

describe('SeoService', () => {
  let service: SeoService;
  let document: Document;

  beforeEach(() => {
    TestBed.configureTestingModule({});
    service = TestBed.inject(SeoService);
    document = TestBed.inject(DOCUMENT);
    document.head.innerHTML = '';
    document.title = '';
  });

  it('actualiza título, meta, canonical y JSON-LD', () => {
    service.setPage({
      title: '  Anime de prueba | AnimeDB  ',
      description: 'Una descripción con   varios   espacios que se normaliza.',
      path: '/media/anime-de-prueba',
      image: 'https://cdn.example.com/poster.jpg',
      type: 'video.tv_show',
      jsonLd: { '@context': 'https://schema.org', '@type': 'TVSeries', name: 'Anime de prueba' },
    });

    expect(TestBed.inject(Title).getTitle()).toBe('Anime de prueba | AnimeDB');
    expect(TestBed.inject(Meta).getTag("name='description'")?.content).toBe(
      'Una descripción con varios espacios que se normaliza.',
    );
    expect(TestBed.inject(Meta).getTag("property='og:type'")?.content).toBe('video.tv_show');
    expect(TestBed.inject(Meta).getTag("name='robots'")?.content).toBe('index, follow');
    expect(TestBed.inject(Meta).getTag("property='og:image'")?.content).toBe(
      'https://cdn.example.com/poster.jpg',
    );

    const canonical = document.head.querySelector<HTMLLinkElement>("link[rel='canonical']");
    expect(canonical?.getAttribute('href')).toBe(`${document.location.origin}/media/anime-de-prueba`);

    const jsonLd = document.head.querySelector<HTMLScriptElement>("script[data-seo='jsonld']");
    expect(jsonLd?.type).toBe('application/ld+json');
    expect(JSON.parse(jsonLd?.textContent ?? '{}')).toMatchObject({
      '@type': 'TVSeries',
      name: 'Anime de prueba',
    });
  });

  it('recorta descripciones largas y limpia metadatos al quitar datos', () => {
    const longDescription = 'a'.repeat(240);
    service.setPage({
      title: 'Primera',
      description: longDescription,
      image: '/img.jpg',
      noindex: true,
      jsonLd: { '@type': 'Movie' },
    });

    const meta = TestBed.inject(Meta);
    const description = meta.getTag("name='description'")?.content ?? '';
    expect(description.length).toBeLessThanOrEqual(160);
    expect(description.endsWith('…')).toBe(true);
    expect(meta.getTag("name='robots'")?.content).toBe('noindex, nofollow');

    service.setPage({ title: 'Segunda', description: 'Corta', jsonLd: null });
    expect(meta.getTag("property='og:image'")).toBeNull();
    expect(meta.getTag("name='twitter:image'")).toBeNull();
    expect(meta.getTag("property='og:url'")).toBeNull();
    expect(document.head.querySelector("link[rel='canonical']")).toBeNull();
    expect(document.head.querySelector("script[data-seo='jsonld']")).toBeNull();
  });

  it('resuelve URLs absolutas y conserva las ya absolutas', () => {
    expect(service.absoluteUrl('https://example.com/a')).toBe('https://example.com/a');
    expect(service.absoluteUrl('/media/foo')).toBe(`${document.location.origin}/media/foo`);
  });
});
