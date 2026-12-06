import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, RouterLink } from '@angular/router';
import { forkJoin, Observable, of, switchMap } from 'rxjs';

import { VideoAdminCard } from '../../../components/video-admin-card/video-admin-card';
import {
  Episode,
  EpisodeRequest,
  EpisodeStatus,
  EpisodeSummary,
} from '../../../models/episode.model';
import {
  ImageAsset,
  ImageType,
  MediaDetail,
  PageResponse,
} from '../../../models/media.model';
import { Season, SeasonRequest } from '../../../models/season.model';
import { SourceType } from '../../../models/video.model';
import { ApiService } from '../../../services/api.service';
import { ImageOwnerType, ImageService } from '../../../services/image.service';
import { MediaService } from '../../../services/media.service';
import { SeasonService } from '../../../services/season.service';
import { VideoService } from '../../../services/video.service';

type ManageTab = 'seasons' | 'episodes' | 'videos' | 'images';
type ImageOwnerMode = Exclude<ImageOwnerType, 'PROFILE'>;

@Component({
  imports: [FormsModule, RouterLink, VideoAdminCard],
  selector: 'app-admin-manage',
  styleUrl: './admin-manage.page.scss',
  templateUrl: './admin-manage.page.html',
})
export class AdminManagePage implements OnInit {
  private readonly route = inject(ActivatedRoute);
  private readonly mediaService = inject(MediaService);
  private readonly seasonService = inject(SeasonService);
  private readonly videoService = inject(VideoService);
  private readonly imageService = inject(ImageService);
  private readonly api = inject(ApiService);

  mediaId = 0;
  readonly media = signal<MediaDetail | null>(null);
  readonly loading = signal(true);
  readonly error = signal(false);
  readonly activeTab = signal<ManageTab>('seasons');

  // Temporadas
  nextSeasonNumber = 1;
  seasonForm = {
    id: null as number | null,
    seasonNumber: 1,
    title: '',
    synopsis: '',
    releaseYear: null as number | null,
  };
  readonly savingSeason = signal(false);
  readonly seasonMessage = signal('');
  readonly seasonError = signal('');

  // Episodios
  readonly selectedSeasonId = signal<number | null>(null);
  readonly episodePage = signal<PageResponse<EpisodeSummary> | null>(null);
  readonly episodesLoading = signal(false);
  readonly episodesError = signal(false);
  episodeSearch = '';
  readonly episodeFormOpen = signal(false);
  episodeForm = {
    id: null as number | null,
    episodeNumber: 1,
    title: '',
    synopsis: '',
    durationSeconds: null as number | null,
    airDate: '',
    status: 'ACTIVE' as EpisodeStatus,
  };
  readonly savingEpisode = signal(false);
  readonly episodeMessage = signal('');
  readonly episodeErrorMsg = signal('');

  readonly selectedEpisode = signal<Episode | null>(null);
  readonly episodeDetailLoading = signal(false);

  // Vídeos
  mediaVideoForm = {
    sourceType: 'URL' as SourceType,
    url: '',
    label: '',
    quality: '',
    audioLanguage: '',
    primary: false,
  };
  episodeVideoForm = {
    sourceType: 'URL' as SourceType,
    url: '',
    label: '',
    quality: '',
    audioLanguage: '',
    primary: false,
  };
  videoUploadForm = {
    file: null as File | null,
    label: '',
    quality: '',
    audioLanguage: '',
    primary: false,
    overwrite: false,
  };
  readonly savingVideo = signal(false);
  readonly uploadingVideo = signal(false);
  readonly videoMessage = signal('');
  readonly videoError = signal('');

  // Imágenes
  readonly images = signal<ImageAsset[]>([]);
  readonly imageOwnerType = signal<ImageOwnerMode>('MEDIA');
  readonly imageSeasonId = signal<number | null>(null);
  readonly imageEpisodeId = signal<number | null>(null);
  readonly imageEpisodes = signal<EpisodeSummary[]>([]);
  readonly imageEpisodesLoading = signal(false);
  imageType: ImageType = 'POSTER';
  imageFile: File | null = null;
  imageAltText = '';
  readonly uploadingImage = signal(false);
  readonly uploadingThumbnailId = signal<number | null>(null);
  readonly imageMessage = signal('');
  readonly imageError = signal('');

  readonly episodesPerPage = 24;
  readonly statuses: EpisodeStatus[] = ['ACTIVE', 'INACTIVE', 'UPCOMING'];

  ngOnInit(): void {
    const id = Number(this.route.snapshot.paramMap.get('id'));

    if (!id || id <= 0) {
      this.loading.set(false);
      this.error.set(true);
      return;
    }

    this.mediaId = id;
    this.loadMedia();
  }

  loadMedia(): void {
    this.loading.set(true);
    this.error.set(false);

    this.mediaService.getById(this.mediaId).subscribe({
      next: (media) => {
        this.applyMedia(media);
        this.loading.set(false);
        this.loadImages();
      },
      error: (err) => {
        console.error('Error al cargar el medio:', err);
        this.error.set(true);
        this.loading.set(false);
      },
    });
  }

  setTab(tab: ManageTab): void {
    this.activeTab.set(tab);
    this.seasonMessage.set('');
    this.seasonError.set('');
    this.episodeMessage.set('');
    this.episodeErrorMsg.set('');
    this.videoMessage.set('');
    this.videoError.set('');
    this.imageMessage.set('');
    this.imageError.set('');
  }

  // ============================================================
  // Temporadas
  // ============================================================

  newSeason(): void {
    this.seasonForm = {
      id: null,
      seasonNumber: this.nextSeasonNumber,
      title: '',
      synopsis: '',
      releaseYear: null,
    };
    this.seasonMessage.set('');
    this.seasonError.set('');
  }

  editSeason(season: Season): void {
    this.seasonForm = {
      id: season.id,
      seasonNumber: season.seasonNumber,
      title: season.title ?? '',
      synopsis: season.synopsis ?? '',
      releaseYear: season.releaseYear ?? null,
    };
    this.seasonMessage.set('');
    this.seasonError.set('');
  }

  cancelSeasonEdit(): void {
    this.resetSeasonForm();
  }

  saveSeason(): void {
    this.seasonMessage.set('');
    this.seasonError.set('');

    if (!this.seasonForm.seasonNumber || this.seasonForm.seasonNumber < 1) {
      this.seasonError.set('El número de temporada es obligatorio.');
      return;
    }

    const payload: SeasonRequest = {
      seasonNumber: Number(this.seasonForm.seasonNumber),
      title: this.clean(this.seasonForm.title),
      synopsis: this.clean(this.seasonForm.synopsis),
      releaseYear: this.seasonForm.releaseYear ?? undefined,
    };

    this.savingSeason.set(true);
    const request$ = this.seasonForm.id
      ? this.seasonService.update(this.seasonForm.id, payload)
      : this.seasonService.create(this.mediaId, payload);

    request$.subscribe({
      next: () => {
        this.savingSeason.set(false);
        this.seasonMessage.set('Temporada guardada correctamente.');
        this.resetSeasonForm();
        this.reloadMedia();
      },
      error: (err) => {
        console.error('Error al guardar la temporada:', err);
        this.savingSeason.set(false);
        this.seasonError.set(err?.error?.message ?? 'No se pudo guardar la temporada.');
      },
    });
  }

  deleteSeason(season: Season): void {
    if (
      !confirm(
        `¿Eliminar la temporada ${season.seasonNumber} y todos sus episodios?`,
      )
    ) {
      return;
    }

    this.seasonService.delete(season.id).subscribe({
      next: () => {
        this.seasonMessage.set('Temporada eliminada.');
        if (this.selectedSeasonId() === season.id) {
          this.selectedSeasonId.set(null);
          this.episodePage.set(null);
          this.selectedEpisode.set(null);
        }
        this.reloadMedia();
      },
      error: (err) => {
        console.error('Error al eliminar la temporada:', err);
        this.seasonError.set(err?.error?.message ?? 'No se pudo eliminar la temporada.');
      },
    });
  }

  manageSeasonEpisodes(season: Season): void {
    this.setTab('episodes');
    this.selectSeason(season.id);
  }

  // ============================================================
  // Episodios
  // ============================================================

  selectSeason(seasonId: number | null): void {
    this.selectedSeasonId.set(seasonId);
    this.selectedEpisode.set(null);
    this.episodeFormOpen.set(false);
    this.episodeSearch = '';
    this.episodePage.set(null);
    this.episodeMessage.set('');
    this.episodeErrorMsg.set('');
    this.loadEpisodePage(0);
  }

  loadEpisodePage(page = 0): void {
    const seasonId = this.selectedSeasonId();
    if (!seasonId) {
      return;
    }

    this.episodesLoading.set(true);
    this.episodesError.set(false);

    this.seasonService
      .getEpisodePageById(seasonId, page, this.episodesPerPage, this.episodeSearch)
      .subscribe({
        next: (response) => {
          this.episodePage.set(response);
          this.episodesLoading.set(false);
        },
        error: (err) => {
          console.error('Error al cargar los episodios:', err);
          this.episodesError.set(true);
          this.episodesLoading.set(false);
        },
      });
  }

  searchEpisodes(): void {
    this.loadEpisodePage(0);
  }

  clearEpisodeSearch(): void {
    this.episodeSearch = '';
    this.loadEpisodePage(0);
  }

  changeEpisodePage(page: number): void {
    const current = this.episodePage();
    if (!current || page < 0 || page >= current.totalPages) {
      return;
    }
    this.loadEpisodePage(page);
  }

  newEpisode(): void {
    if (!this.selectedSeasonId()) {
      this.episodeErrorMsg.set('Selecciona una temporada antes de crear episodios.');
      return;
    }

    const lastNumber = this.episodePage()?.content.reduce(
      (max, episode) => Math.max(max, episode.episodeNumber),
      0,
    );

    this.episodeForm = {
      id: null,
      episodeNumber: (lastNumber ?? 0) + 1,
      title: '',
      synopsis: '',
      durationSeconds: null,
      airDate: '',
      status: 'ACTIVE',
    };
    this.episodeFormOpen.set(true);
    this.episodeMessage.set('');
    this.episodeErrorMsg.set('');
  }

  editEpisode(episode: EpisodeSummary): void {
    this.episodeForm = {
      id: episode.id,
      episodeNumber: episode.episodeNumber,
      title: episode.title,
      synopsis: episode.synopsis ?? '',
      durationSeconds: episode.durationSeconds ?? null,
      airDate: episode.airDate ?? '',
      status: episode.status,
    };
    this.episodeFormOpen.set(true);
    this.episodeMessage.set('');
    this.episodeErrorMsg.set('');
  }

  cancelEpisodeForm(): void {
    this.episodeFormOpen.set(false);
    this.episodeForm = {
      id: null,
      episodeNumber: 1,
      title: '',
      synopsis: '',
      durationSeconds: null,
      airDate: '',
      status: 'ACTIVE',
    };
  }

  saveEpisode(): void {
    this.episodeMessage.set('');
    this.episodeErrorMsg.set('');

    if (!this.selectedSeasonId() && !this.episodeForm.id) {
      this.episodeErrorMsg.set('Selecciona una temporada.');
      return;
    }
    if (!this.episodeForm.title.trim()) {
      this.episodeErrorMsg.set('El título del episodio es obligatorio.');
      return;
    }
    if (!this.episodeForm.episodeNumber || this.episodeForm.episodeNumber < 1) {
      this.episodeErrorMsg.set('El número de episodio es obligatorio.');
      return;
    }

    const payload: EpisodeRequest = {
      episodeNumber: Number(this.episodeForm.episodeNumber),
      title: this.episodeForm.title.trim(),
      synopsis: this.clean(this.episodeForm.synopsis),
      durationSeconds: this.episodeForm.durationSeconds ?? undefined,
      airDate: this.episodeForm.airDate || undefined,
      status: this.episodeForm.status,
    };

    this.savingEpisode.set(true);
    const request$ = this.episodeForm.id
      ? this.seasonService.updateEpisode(this.episodeForm.id, payload)
      : this.seasonService.createEpisode(this.selectedSeasonId()!, payload);

    request$.subscribe({
      next: () => {
        this.savingEpisode.set(false);
        this.episodeMessage.set('Episodio guardado correctamente.');
        this.episodeFormOpen.set(false);
        this.reloadMedia();
      },
      error: (err) => {
        console.error('Error al guardar el episodio:', err);
        this.savingEpisode.set(false);
        this.episodeErrorMsg.set(err?.error?.message ?? 'No se pudo guardar el episodio.');
      },
    });
  }

  deleteEpisode(episode: EpisodeSummary): void {
    if (!confirm(`¿Eliminar el episodio ${episode.episodeNumber} «${episode.title}»?`)) {
      return;
    }

    this.seasonService.deleteEpisode(episode.id).subscribe({
      next: () => {
        if (this.selectedEpisode()?.id === episode.id) {
          this.selectedEpisode.set(null);
        }
        this.episodeMessage.set('Episodio eliminado.');
        this.reloadMedia();
      },
      error: (err) => {
        console.error('Error al eliminar el episodio:', err);
        this.episodeErrorMsg.set(err?.error?.message ?? 'No se pudo eliminar el episodio.');
      },
    });
  }

  manageEpisodeVideos(episode: EpisodeSummary): void {
    this.setTab('episodes');
    this.loadEpisodeDetail(episode.id);
  }

  loadEpisodeDetail(episodeId: number): void {
    this.episodeDetailLoading.set(true);
    this.selectedEpisode.set(null);

    this.seasonService.getEpisodeById(episodeId).subscribe({
      next: (episode) => {
        this.selectedEpisode.set(episode);
        this.episodeDetailLoading.set(false);
      },
      error: (err) => {
        console.error('Error al cargar el episodio:', err);
        this.episodeDetailLoading.set(false);
        this.episodeErrorMsg.set(err?.error?.message ?? 'No se pudo cargar el episodio.');
      },
    });
  }

  refreshSelectedEpisode(): void {
    const episode = this.selectedEpisode();
    if (episode) {
      this.loadEpisodeDetail(episode.id);
    }
  }

  closeSelectedEpisode(): void {
    this.selectedEpisode.set(null);
    this.videoMessage.set('');
    this.videoError.set('');
  }

  // ============================================================
  // Vídeos
  // ============================================================

  addMediaVideo(): void {
    this.videoMessage.set('');
    this.videoError.set('');

    if (!this.mediaVideoForm.url.trim()) {
      this.videoError.set('La URL del vídeo es obligatoria.');
      return;
    }

    this.savingVideo.set(true);
    this.videoService
      .createForMedia(this.mediaId, {
        sourceType: this.mediaVideoForm.sourceType,
        url: this.mediaVideoForm.url.trim(),
        label: this.clean(this.mediaVideoForm.label),
        quality: this.clean(this.mediaVideoForm.quality),
        audioLanguage: this.clean(this.mediaVideoForm.audioLanguage),
        primary: this.mediaVideoForm.primary,
      })
      .subscribe({
        next: () => {
          this.savingVideo.set(false);
          this.videoMessage.set('Fuente de vídeo añadida.');
          this.mediaVideoForm.url = '';
          this.mediaVideoForm.label = '';
          this.mediaVideoForm.quality = '';
          this.mediaVideoForm.audioLanguage = '';
          this.mediaVideoForm.primary = false;
          this.reloadMedia();
        },
        error: (err) => {
          console.error('Error al añadir el vídeo:', err);
          this.savingVideo.set(false);
          this.videoError.set(err?.error?.message ?? 'No se pudo añadir el vídeo.');
        },
      });
  }

  addEpisodeVideo(): void {
    this.videoMessage.set('');
    this.videoError.set('');

    const episode = this.selectedEpisode();
    if (!episode) {
      this.videoError.set('Selecciona un episodio.');
      return;
    }
    if (!this.episodeVideoForm.url.trim()) {
      this.videoError.set('La URL del vídeo es obligatoria.');
      return;
    }

    this.savingVideo.set(true);
    this.videoService
      .createForEpisode(episode.id, {
        sourceType: this.episodeVideoForm.sourceType,
        url: this.episodeVideoForm.url.trim(),
        label: this.clean(this.episodeVideoForm.label),
        quality: this.clean(this.episodeVideoForm.quality),
        audioLanguage: this.clean(this.episodeVideoForm.audioLanguage),
        primary: this.episodeVideoForm.primary,
      })
      .subscribe({
        next: () => {
          this.savingVideo.set(false);
          this.videoMessage.set('Fuente de vídeo añadida al episodio.');
          this.episodeVideoForm.url = '';
          this.episodeVideoForm.label = '';
          this.episodeVideoForm.quality = '';
          this.episodeVideoForm.audioLanguage = '';
          this.episodeVideoForm.primary = false;
          this.refreshSelectedEpisode();
        },
        error: (err) => {
          console.error('Error al añadir el vídeo del episodio:', err);
          this.savingVideo.set(false);
          this.videoError.set(err?.error?.message ?? 'No se pudo añadir el vídeo.');
        },
      });
  }

  onVideoFileSelected(event: Event): void {
    const input = event.target as HTMLInputElement;
    this.videoUploadForm.file = input.files?.[0] ?? null;
  }

  uploadVideo(target: 'media' | 'episode'): void {
    this.videoMessage.set('');
    this.videoError.set('');

    if (!this.videoUploadForm.file) {
      this.videoError.set('Selecciona un archivo de vídeo.');
      return;
    }
    const episode = this.selectedEpisode();
    if (target === 'episode' && !episode) {
      this.videoError.set('Selecciona un episodio.');
      return;
    }

    const options = {
      label: this.clean(this.videoUploadForm.label),
      quality: this.clean(this.videoUploadForm.quality),
      audioLanguage: this.clean(this.videoUploadForm.audioLanguage),
      primary: this.videoUploadForm.primary,
      overwrite: this.videoUploadForm.overwrite,
    };

    const file = this.videoUploadForm.file;
    this.uploadingVideo.set(true);

    const request$ =
      target === 'media'
        ? this.videoService.uploadForMedia(this.mediaId, file, options)
        : this.videoService.uploadForEpisode(episode!.id, file, options);

    request$.subscribe({
      next: () => {
        this.uploadingVideo.set(false);
        this.videoUploadForm.file = null;
        this.videoMessage.set('Archivo subido y registrado correctamente.');
        if (target === 'media') {
          this.reloadMedia();
        } else {
          this.refreshSelectedEpisode();
        }
      },
      error: (err) => {
        console.error('Error al subir el vídeo:', err);
        this.uploadingVideo.set(false);
        this.videoError.set(err?.error?.message ?? 'No se pudo subir el vídeo.');
      },
    });
  }

  // ============================================================
  // Imágenes
  // ============================================================

  loadImages(): void {
    const ownerId = this.imageOwnerId();
    if (!ownerId) {
      this.images.set([]);
      return;
    }

    this.imageService.list(this.imageOwnerType(), ownerId).subscribe({
      next: (images) => this.images.set(images),
      error: (err) => {
        console.error('Error al cargar las imágenes:', err);
        this.imageError.set('No se pudieron cargar las imágenes.');
      },
    });
  }

  setImageOwner(type: ImageOwnerMode): void {
    this.imageOwnerType.set(type);
    this.imageEpisodeId.set(null);
    this.imageType = this.availableImageTypes[0];

    if (type !== 'MEDIA') {
      const seasonId = this.imageSeasonId() ?? this.media()?.seasons[0]?.id ?? null;
      this.imageSeasonId.set(seasonId);
      this.loadImageEpisodes(seasonId);
    }

    this.loadImages();
  }

  selectImageSeason(seasonId: number | null): void {
    this.imageSeasonId.set(seasonId);
    this.imageEpisodeId.set(null);

    if (this.imageOwnerType() === 'EPISODE') {
      this.loadImageEpisodes(seasonId);
    }

    this.loadImages();
  }

  selectImageEpisode(episodeId: number | null): void {
    this.imageEpisodeId.set(episodeId);
    this.loadImages();
  }

  imageOwnerId(): number | null {
    switch (this.imageOwnerType()) {
      case 'SEASON':
        return this.imageSeasonId();
      case 'EPISODE':
        return this.imageEpisodeId();
      default:
        return this.mediaId;
    }
  }

  get availableImageTypes(): ImageType[] {
    switch (this.imageOwnerType()) {
      case 'EPISODE':
        return ['THUMBNAIL'];
      case 'SEASON':
        return ['POSTER', 'BACKDROP'];
      default:
        return ['POSTER', 'BACKDROP', 'GALLERY', 'LOGO'];
    }
  }

  get imageOwnerLabel(): string {
    switch (this.imageOwnerType()) {
      case 'SEASON': {
        const season = this.media()?.seasons.find(
          (item) => item.id === this.imageSeasonId(),
        );
        return season
          ? `Temporada ${season.seasonNumber}${season.title ? ` · ${season.title}` : ''}`
          : 'esta temporada';
      }
      case 'EPISODE': {
        const episode = this.imageEpisodes().find(
          (item) => item.id === this.imageEpisodeId(),
        );
        return episode
          ? `Episodio ${episode.episodeNumber} · ${episode.title}`
          : 'este episodio';
      }
      default:
        return this.media()?.title || 'este medio';
    }
  }

  onImageFileSelected(event: Event): void {
    const input = event.target as HTMLInputElement;
    this.imageFile = input.files?.[0] ?? null;
  }

  uploadImage(): void {
    this.imageMessage.set('');
    this.imageError.set('');

    if (!this.imageFile) {
      this.imageError.set('Selecciona un archivo de imagen.');
      return;
    }

    const ownerId = this.imageOwnerId();
    if (!ownerId) {
      this.imageError.set('Selecciona el propietario de la imagen.');
      return;
    }

    this.uploadingImage.set(true);
    this.uploadReplacingImage(
      this.imageOwnerType(),
      ownerId,
      this.imageType,
      this.imageFile,
      this.imageAltText,
    ).subscribe({
      next: () => {
        this.uploadingImage.set(false);
        this.imageFile = null;
        this.imageAltText = '';
        this.imageMessage.set('Imagen subida correctamente.');
        this.loadImages();
        this.refreshAfterImageChange();
      },
      error: (err) => {
        console.error('Error al subir la imagen:', err);
        this.uploadingImage.set(false);
        this.imageError.set(err?.error?.message ?? 'No se pudo subir la imagen.');
      },
    });
  }

  uploadEpisodeThumbnail(episode: EpisodeSummary, event: Event): void {
    const input = event.target as HTMLInputElement;
    const file = input.files?.[0] ?? null;
    input.value = '';

    if (!file) {
      return;
    }

    this.episodeMessage.set('');
    this.episodeErrorMsg.set('');
    this.uploadingThumbnailId.set(episode.id);

    this.uploadReplacingImage(
      'EPISODE',
      episode.id,
      'THUMBNAIL',
      file,
      `Miniatura E${episode.episodeNumber}`,
    ).subscribe({
      next: () => {
        this.uploadingThumbnailId.set(null);
        this.episodeMessage.set('Miniatura actualizada correctamente.');
        this.loadEpisodePage(this.episodePage()?.number ?? 0);
        if (this.selectedEpisode()?.id === episode.id) {
          this.refreshSelectedEpisode();
        }
      },
      error: (err) => {
        console.error('Error al subir la miniatura:', err);
        this.uploadingThumbnailId.set(null);
        this.episodeErrorMsg.set(
          err?.error?.message ?? 'No se pudo subir la miniatura.',
        );
      },
    });
  }

  deleteImage(image: ImageAsset): void {
    if (!confirm(`¿Eliminar la imagen ${image.imageType}?`)) {
      return;
    }

    this.imageService.delete(image.id).subscribe({
      next: () => {
        this.imageMessage.set('Imagen eliminada.');
        this.loadImages();
        this.refreshAfterImageChange();
      },
      error: (err) => {
        console.error('Error al eliminar la imagen:', err);
        this.imageError.set(err?.error?.message ?? 'No se pudo eliminar la imagen.');
      },
    });
  }

  private uploadReplacingImage(
    ownerType: ImageOwnerType,
    ownerId: number,
    imageType: ImageType,
    file: File,
    altText?: string,
  ): Observable<ImageAsset> {
    return this.imageService.list(ownerType, ownerId).pipe(
      switchMap((images) => {
        if (imageType === 'GALLERY') {
          return of(null);
        }

        const duplicates = images.filter(
          (image) => image.imageType === imageType,
        );
        if (duplicates.length === 0) {
          return of(null);
        }

        return forkJoin(
          duplicates.map((image) => this.imageService.delete(image.id)),
        );
      }),
      switchMap(() =>
        this.imageService.upload(ownerType, ownerId, imageType, file, altText),
      ),
    );
  }

  private loadImageEpisodes(seasonId: number | null): void {
    if (!seasonId || this.imageOwnerType() !== 'EPISODE') {
      this.imageEpisodes.set([]);
      return;
    }

    this.imageEpisodesLoading.set(true);
    this.seasonService.getEpisodePageById(seasonId, 0, 200).subscribe({
      next: (page) => {
        this.imageEpisodes.set(page.content);
        this.imageEpisodesLoading.set(false);
      },
      error: (err) => {
        console.error('Error al cargar los episodios para las imágenes:', err);
        this.imageEpisodes.set([]);
        this.imageEpisodesLoading.set(false);
      },
    });
  }

  private refreshAfterImageChange(): void {
    if (this.imageOwnerType() === 'MEDIA' || this.imageOwnerType() === 'SEASON') {
      this.reloadMedia();
    }
    if (this.imageOwnerType() === 'EPISODE') {
      this.loadEpisodePage(this.episodePage()?.number ?? 0);
    }
  }

  resolveUrl(path?: string | null): string | undefined {
    return this.api.resolve(path);
  }

  formatDuration(seconds?: number | null): string {
    if (!seconds || seconds <= 0) {
      return '—';
    }

    const hours = Math.floor(seconds / 3600);
    const minutes = Math.floor((seconds % 3600) / 60);
    const remaining = seconds % 60;

    if (hours > 0) {
      return `${hours}:${minutes.toString().padStart(2, '0')}:${remaining
        .toString()
        .padStart(2, '0')}`;
    }
    return `${minutes}:${remaining.toString().padStart(2, '0')}`;
  }

  // ============================================================
  // Internos
  // ============================================================

  private applyMedia(media: MediaDetail): void {
    this.media.set(media);
    this.nextSeasonNumber = media.seasons.length
      ? Math.max(...media.seasons.map((season) => season.seasonNumber)) + 1
      : 1;

    if (!this.seasonForm.id) {
      this.seasonForm.seasonNumber = this.nextSeasonNumber;
    }

    if (
      this.selectedSeasonId() &&
      media.seasons.some((season) => season.id === this.selectedSeasonId())
    ) {
      // Conserva la temporada seleccionada.
    } else if (media.seasons.length > 0) {
      this.selectedSeasonId.set(media.seasons[0].id);
    } else {
      this.selectedSeasonId.set(null);
      this.episodePage.set(null);
      this.selectedEpisode.set(null);
    }

    if (!media.seasons.some((season) => season.id === this.imageSeasonId())) {
      this.imageSeasonId.set(media.seasons[0]?.id ?? null);
    }

    const seasonId = this.selectedSeasonId();
    if (seasonId) {
      this.loadEpisodePage(this.episodePage()?.number ?? 0);
    }
  }

  reloadMedia(): void {
    this.mediaService.getById(this.mediaId).subscribe({
      next: (media) => this.applyMedia(media),
      error: (err) => console.error('Error al recargar el medio:', err),
    });
  }

  private resetSeasonForm(): void {
    this.seasonForm = {
      id: null,
      seasonNumber: this.nextSeasonNumber,
      title: '',
      synopsis: '',
      releaseYear: null,
    };
  }

  private clean(value: string): string | undefined {
    const trimmed = value?.trim();
    return trimmed ? trimmed : undefined;
  }
}
