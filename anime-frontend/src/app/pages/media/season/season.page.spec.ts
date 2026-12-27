import { Component, signal } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { RouterTestingHarness } from '@angular/router/testing';
import { of } from 'rxjs';

import { AccountSession, MediaUserState } from '../../../models/account.model';
import { Episode, EpisodeSummary } from '../../../models/episode.model';
import { MediaDetail, PageResponse } from '../../../models/media.model';
import { Season } from '../../../models/season.model';
import { VideoSource } from '../../../models/video.model';
import { AccountService } from '../../../services/account.service';
import { ApiService } from '../../../services/api.service';
import { MediaService } from '../../../services/media.service';
import { SeasonService } from '../../../services/season.service';
import { SeoService } from '../../../services/seo.service';
import { SeasonPage } from './season.page';

const video = (id: number, streamUrl: string, primary = false): VideoSource => ({
  id,
  sourceType: 'URL',
  primary,
  streamUrl,
  subtitles: [],
});

const episodeOne: Episode = {
  id: 11,
  episodeNumber: 1,
  title: 'El inicio',
  status: 'ACTIVE',
  videos: [video(101, '/stream/ep1-main', true), video(102, '/stream/ep1-alt')],
};

const episodeTwo: Episode = {
  id: 12,
  episodeNumber: 2,
  title: 'El regreso',
  status: 'ACTIVE',
  videos: [video(201, '/stream/ep2-main', true)],
};

const summary = (episode: Episode): EpisodeSummary => ({
  id: episode.id,
  episodeNumber: episode.episodeNumber,
  title: episode.title,
  synopsis: episode.synopsis,
  durationSeconds: episode.durationSeconds,
  airDate: episode.airDate,
  status: episode.status,
  thumbnailUrl: episode.thumbnailUrl,
  videoCount: episode.videos.length,
});

const season: Season = {
  id: 1,
  seasonNumber: 1,
  title: 'Temporada 1',
  episodeCount: 2,
  episodes: [],
};

const media: MediaDetail = {
  id: 3,
  title: 'Serie de prueba',
  slug: 'serie-de-prueba',
  category: 'ANIME',
  format: 'SERIES',
  status: 'FINISHED',
  featured: true,
  gallery: [],
  genres: [],
  videos: [],
  seasons: [season],
  seasonCount: 1,
  episodeCount: 2,
};

const episodePage: PageResponse<EpisodeSummary> = {
  content: [summary(episodeOne), summary(episodeTwo)],
  totalPages: 1,
  totalElements: 2,
  size: 24,
  number: 0,
  numberOfElements: 2,
  first: true,
  last: true,
  empty: false,
};

const userState: MediaUserState = {
  mediaId: 3,
  favorite: false,
  rating: null,
  watched: false,
  positionSeconds: 0,
  episodes: [],
  seasons: [],
};

@Component({ template: '' })
class BlankComponent {}

describe('SeasonPage', () => {
  let pauseSpy: ReturnType<typeof vi.spyOn>;
  let loadSpy: ReturnType<typeof vi.spyOn>;
  let saveProgress: ReturnType<typeof vi.fn>;
  let getEpisode: ReturnType<typeof vi.fn>;

  beforeEach(() => {
    localStorage.clear();
    pauseSpy = vi.spyOn(HTMLMediaElement.prototype, 'pause').mockImplementation(() => undefined);
    loadSpy = vi.spyOn(HTMLMediaElement.prototype, 'load').mockImplementation(() => undefined);

    const session: AccountSession = {
      id: 1,
      email: 'test@example.com',
      name: 'Test',
      mustChangePassword: false,
      createdAt: '2026-01-01T00:00:00Z',
    };
    saveProgress = vi.fn(() => of(userState));
    getEpisode = vi.fn((_slug: string, _season: number, number: number) =>
      of(number === 1 ? episodeOne : episodeTwo),
    );

    TestBed.configureTestingModule({
      providers: [
        provideRouter([
          { path: 'media/:slug/seasons/:seasonNumber', component: SeasonPage },
          { path: 'blank', component: BlankComponent },
        ]),
        { provide: MediaService, useValue: { getBySlug: vi.fn(() => of(media)) } },
        {
          provide: SeasonService,
          useValue: {
            getEpisodePage: vi.fn(() => of(episodePage)),
            getEpisode,
          },
        },
        {
          provide: AccountService,
          useValue: {
            session: signal<AccountSession | null>(session),
            ensureSession: vi.fn(() => of(session)),
            getMediaState: vi.fn(() => of(userState)),
            saveProgress,
          },
        },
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
    localStorage.clear();
  });

  async function openEpisodeOne(): Promise<{
    harness: RouterTestingHarness;
    element: HTMLElement;
    player: HTMLVideoElement;
  }> {
    const harness = await RouterTestingHarness.create();
    await harness.navigateByUrl('/media/serie-de-prueba/seasons/1?episode=1', SeasonPage);
    harness.detectChanges();
    await harness.fixture.whenStable();
    harness.detectChanges();

    const element = harness.routeNativeElement as HTMLElement;
    const player = element.querySelector('video') as HTMLVideoElement;
    return { harness, element, player };
  }

  it('libera la conexión al cambiar de fuente y guarda la posición actual', async () => {
    const { harness, element, player } = await openEpisodeOne();
    expect(player.src.endsWith('/stream/ep1-main')).toBe(true);
    expect(player.getAttribute('preload')).toBe('none');

    Object.defineProperty(player, 'currentTime', { value: 42, configurable: true, writable: true });
    Object.defineProperty(player, 'duration', { value: 1200, configurable: true });

    const sources = element.querySelectorAll<HTMLButtonElement>('.source-button');
    expect(sources).toHaveLength(2);
    sources[1].click();
    harness.detectChanges();

    expect(pauseSpy).toHaveBeenCalled();
    expect(loadSpy).toHaveBeenCalled();
    expect(player.src.endsWith('/stream/ep1-alt')).toBe(true);
    expect(saveProgress).toHaveBeenCalledWith({
      episodeId: episodeOne.id,
      positionSeconds: 42,
      durationSeconds: 1200,
      completed: false,
    });
  });

  it('corta el vídeo actual al elegir otro episodio y guarda su progreso', async () => {
    const { harness, element, player } = await openEpisodeOne();
    Object.defineProperty(player, 'currentTime', { value: 60, configurable: true, writable: true });
    Object.defineProperty(player, 'duration', { value: 1200, configurable: true });

    const cards = Array.from(element.querySelectorAll<HTMLButtonElement>('.episode-card'));
    const secondCard = cards.find((card) => (card.textContent ?? '').includes('T1E2'));
    expect(secondCard).toBeTruthy();

    secondCard!.click();
    harness.detectChanges();
    await harness.fixture.whenStable();
    harness.detectChanges();

    expect(pauseSpy).toHaveBeenCalled();
    expect(loadSpy).toHaveBeenCalled();
    expect(getEpisode).toHaveBeenCalledWith('serie-de-prueba', 1, 2);
    expect(saveProgress).toHaveBeenCalledWith({
      episodeId: episodeOne.id,
      positionSeconds: 60,
      durationSeconds: 1200,
      completed: false,
    });

    const updatedPlayer = element.querySelector('video') as HTMLVideoElement;
    expect(updatedPlayer.src.endsWith('/stream/ep2-main')).toBe(true);
    expect((element.textContent ?? '').includes('El regreso')).toBe(true);
  });

  it('libera el vídeo al abandonar la pantalla de la temporada', async () => {
    const { harness, player } = await openEpisodeOne();
    pauseSpy.mockClear();
    loadSpy.mockClear();

    await harness.navigateByUrl('/blank');
    harness.detectChanges();

    expect(pauseSpy).toHaveBeenCalled();
    expect(loadSpy).toHaveBeenCalled();
    expect(player.getAttribute('src')).toBeNull();
  });
});
