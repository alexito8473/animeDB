import { Component, signal, WritableSignal } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { RouterTestingHarness } from '@angular/router/testing';
import { of } from 'rxjs';

import { AccountSession } from '../../../models/account.model';
import { MediaDetail } from '../../../models/media.model';
import { VideoSource } from '../../../models/video.model';
import { AccountService } from '../../../services/account.service';
import { ApiService } from '../../../services/api.service';
import { MediaService } from '../../../services/media.service';
import { SeoService } from '../../../services/seo.service';
import { DetailPage } from './detail.page';

const video = (id: number, streamUrl: string, primary = false): VideoSource => ({
  id,
  sourceType: 'URL',
  primary,
  streamUrl,
  subtitles: [],
});

const media: MediaDetail = {
  id: 7,
  title: 'Película de prueba',
  slug: 'pelicula-de-prueba',
  category: 'ANIME',
  format: 'MOVIE',
  status: 'FINISHED',
  featured: true,
  gallery: [],
  genres: [],
  seasons: [],
  videos: [video(1, '/stream/pelicula-1', true), video(2, '/stream/pelicula-2')],
  seasonCount: 0,
  episodeCount: 0,
};

@Component({ template: '' })
class BlankComponent {}

describe('DetailPage', () => {
  let pauseSpy: ReturnType<typeof vi.spyOn>;
  let loadSpy: ReturnType<typeof vi.spyOn>;
  let responseMedia: MediaDetail;
  let accountStub: {
    session: WritableSignal<AccountSession | null>;
    ensureSession: ReturnType<typeof vi.fn>;
    getMediaState: ReturnType<typeof vi.fn>;
    saveProgress: ReturnType<typeof vi.fn>;
  };

  beforeEach(() => {
    pauseSpy = vi.spyOn(HTMLMediaElement.prototype, 'pause').mockImplementation(() => undefined);
    loadSpy = vi.spyOn(HTMLMediaElement.prototype, 'load').mockImplementation(() => undefined);
    responseMedia = media;
    accountStub = {
      session: signal<AccountSession | null>(null),
      ensureSession: vi.fn(() => of(null)),
      getMediaState: vi.fn(() => of(null)),
      saveProgress: vi.fn(() => of(null)),
    };

    TestBed.configureTestingModule({
      providers: [
        provideRouter([
          { path: 'media/:slug', component: DetailPage },
          { path: 'blank', component: BlankComponent },
        ]),
        { provide: MediaService, useValue: { getBySlug: vi.fn(() => of(responseMedia)) } },
        { provide: AccountService, useValue: accountStub },
        {
          provide: ApiService,
          useValue: { resolve: (path?: string | null) => path ?? undefined },
        },
        { provide: SeoService, useValue: { setPage: vi.fn(), absoluteUrl: (p: string) => p } },
      ],
    });
  });

  afterEach(() => {
    vi.restoreAllMocks();
  });

  it('muestra el reproductor sin abrir la descarga hasta que se reproduce', async () => {
    const harness = await RouterTestingHarness.create();
    await harness.navigateByUrl('/media/pelicula-de-prueba', DetailPage);
    harness.detectChanges();

    const element = harness.routeNativeElement as HTMLElement;
    const player = element.querySelector('video') as HTMLVideoElement;

    expect(player).toBeTruthy();
    expect(player.getAttribute('preload')).toBe('none');
    expect(player.src.endsWith('/stream/pelicula-1')).toBe(true);
    expect(pauseSpy).not.toHaveBeenCalled();
    expect(loadSpy).not.toHaveBeenCalled();
  });

  it('corta la conexión anterior al cambiar de fuente', async () => {
    const harness = await RouterTestingHarness.create();
    await harness.navigateByUrl('/media/pelicula-de-prueba', DetailPage);
    harness.detectChanges();

    const element = harness.routeNativeElement as HTMLElement;
    const player = element.querySelector('video') as HTMLVideoElement;
    const sources = element.querySelectorAll<HTMLButtonElement>('.source-button');
    expect(sources).toHaveLength(2);

    sources[1].click();
    expect(pauseSpy).toHaveBeenCalled();
    expect(loadSpy).toHaveBeenCalled();

    harness.detectChanges();
    expect(player.getAttribute('src')).not.toContain('/stream/pelicula-1');
    expect(player.src.endsWith('/stream/pelicula-2')).toBe(true);
  });

  it('guarda la posición y la conserva al cambiar de fuente', async () => {
    accountStub.session.set({
      id: 1,
      email: 'test@example.com',
      name: 'Test',
      mustChangePassword: false,
      createdAt: '2026-01-01T00:00:00Z',
    });
    const harness = await RouterTestingHarness.create();
    await harness.navigateByUrl('/media/pelicula-de-prueba', DetailPage);
    harness.detectChanges();

    const element = harness.routeNativeElement as HTMLElement;
    const player = element.querySelector('video') as HTMLVideoElement;
    Object.defineProperty(player, 'currentTime', {
      value: 75,
      configurable: true,
      writable: true,
    });
    Object.defineProperty(player, 'duration', { value: 3600, configurable: true });

    element.querySelectorAll<HTMLButtonElement>('.source-button')[1].click();
    harness.detectChanges();

    expect(accountStub.saveProgress).toHaveBeenCalledWith({
      mediaId: media.id,
      positionSeconds: 75,
      durationSeconds: 3600,
      completed: false,
    });
    expect(player.src.endsWith('/stream/pelicula-2')).toBe(true);

    player.dispatchEvent(new Event('loadedmetadata'));
    expect(player.currentTime).toBe(75);
  });

  it('libera el vídeo al destruir la página sin dejar el src activo', async () => {
    const harness = await RouterTestingHarness.create();
    await harness.navigateByUrl('/media/pelicula-de-prueba', DetailPage);
    harness.detectChanges();

    const player = (harness.routeNativeElement as HTMLElement).querySelector(
      'video',
    ) as HTMLVideoElement;
    // Simula que el navegador ya notificó los metadatos y registró el elemento.
    player.dispatchEvent(new Event('loadedmetadata'));

    await harness.navigateByUrl('/blank');
    harness.detectChanges();

    expect(pauseSpy).toHaveBeenCalled();
    expect(loadSpy).toHaveBeenCalled();
    expect(player.getAttribute('src')).toBeNull();
  });

  it('expande y contrae la sinopsis larga', async () => {
    responseMedia = {
      ...media,
      synopsis: 'Una sinopsis muy extensa. '.repeat(30),
    };
    const harness = await RouterTestingHarness.create();
    await harness.navigateByUrl('/media/pelicula-de-prueba', DetailPage);
    harness.detectChanges();

    const element = harness.routeNativeElement as HTMLElement;
    const toggle = element.querySelector<HTMLButtonElement>('.synopsis-toggle');
    expect(toggle).toBeTruthy();
    expect(element.querySelector('.synopsis.expanded')).toBeNull();

    toggle!.click();
    harness.detectChanges();
    expect(element.querySelector('.synopsis.expanded')).toBeTruthy();
    expect(toggle!.getAttribute('aria-expanded')).toBe('true');

    toggle!.click();
    harness.detectChanges();
    expect(element.querySelector('.synopsis.expanded')).toBeNull();
  });

  it('abre la galería ampliada, navega entre imágenes y se cierra con Escape', async () => {
    responseMedia = {
      ...media,
      title: 'Galería de prueba',
      gallery: [
        { id: 1, imageType: 'GALLERY', url: '/img/1.jpg', altText: 'Primera', sortOrder: 0 },
        { id: 2, imageType: 'GALLERY', url: '/img/2.jpg', altText: 'Segunda', sortOrder: 1 },
      ],
    };
    const harness = await RouterTestingHarness.create();
    await harness.navigateByUrl('/media/pelicula-de-prueba', DetailPage);
    harness.detectChanges();

    const element = harness.routeNativeElement as HTMLElement;
    element.querySelectorAll<HTMLButtonElement>('.gallery-item')[0].click();
    harness.detectChanges();

    expect(element.querySelector('.lightbox')).toBeTruthy();
    expect(element.querySelector('.lightbox-caption')?.textContent).toContain('1 / 2');

    element.querySelector<HTMLButtonElement>('.lightbox-nav.next')!.click();
    harness.detectChanges();
    expect(element.querySelector('.lightbox-caption')?.textContent).toContain('2 / 2');
    expect(element.querySelector<HTMLImageElement>('.lightbox-image')?.getAttribute('src')).toBe(
      '/img/2.jpg',
    );

    document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape' }));
    harness.detectChanges();
    expect(element.querySelector('.lightbox')).toBeNull();
  });

  it('muestra la ficha, el tráiler y los géneros enlazados', async () => {
    responseMedia = {
      ...media,
      trailerUrl: 'https://example.com/trailer',
      studio: 'Estudio Prueba',
      country: 'Japón',
      demographic: 'SHOUNEN',
      genres: [{ id: 3, name: 'Acción', slug: 'accion' }],
    };
    const harness = await RouterTestingHarness.create();
    await harness.navigateByUrl('/media/pelicula-de-prueba', DetailPage);
    harness.detectChanges();

    const element = harness.routeNativeElement as HTMLElement;
    expect(element.querySelector('.facts-grid')?.textContent).toContain('Estudio Prueba');
    expect(element.querySelector('.facts-grid')?.textContent).toContain('Shōnen');
    expect(
      element.querySelector<HTMLAnchorElement>('a[href="https://example.com/trailer"]'),
    ).toBeTruthy();
    expect(element.querySelector('.genre-chip')?.textContent).toContain('Acción');
  });
});
