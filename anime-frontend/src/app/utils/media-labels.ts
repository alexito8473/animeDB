import { EpisodeStatus } from '../models/episode.model';
import {
  Demographic,
  MediaCategory,
  MediaFormat,
  MediaStatus,
} from '../models/media.model';

const CATEGORY_LABELS: Record<MediaCategory, string> = {
  ANIME: 'Anime',
  CARTOON: 'Caricatura',
  LIVE_ACTION: 'Acción real',
  OTHER: 'Otro',
};

const FORMAT_LABELS: Record<MediaFormat, string> = {
  SERIES: 'Serie',
  MOVIE: 'Película',
  OVA: 'OVA',
  ONA: 'ONA',
  SPECIAL: 'Especial',
  SHORT: 'Corto',
};

const STATUS_LABELS: Record<MediaStatus, string> = {
  ONGOING: 'En emisión',
  FINISHED: 'Finalizado',
  UPCOMING: 'Próximamente',
  CANCELLED: 'Cancelado',
};

const EPISODE_STATUS_LABELS: Record<EpisodeStatus, string> = {
  ACTIVE: 'Disponible',
  INACTIVE: 'No disponible',
  UPCOMING: 'Próximamente',
};

export function categoryLabel(category: MediaCategory): string {
  return CATEGORY_LABELS[category] ?? category;
}

export function formatLabel(format: MediaFormat): string {
  return FORMAT_LABELS[format] ?? format;
}

export function statusLabel(status: MediaStatus): string {
  return STATUS_LABELS[status] ?? status;
}

export function episodeStatusLabel(status: EpisodeStatus): string {
  return EPISODE_STATUS_LABELS[status] ?? status;
}

export function durationLabel(minutes?: number | null): string | null {
  if (!minutes || minutes <= 0) {
    return null;
  }
  return `${minutes} min`;
}

export function episodeDurationLabel(seconds?: number | null): string | null {
  if (!seconds || seconds <= 0) {
    return null;
  }
  const minutes = Math.round(seconds / 60);
  return `${minutes} min`;
}

export function airDateLabel(value?: string | null): string | null {
  if (!value) {
    return null;
  }
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) {
    return value;
  }
  try {
    return new Intl.DateTimeFormat('es-ES', {
      day: '2-digit',
      month: 'short',
      year: 'numeric',
    }).format(date);
  } catch {
    return value;
  }
}

export function pendingReleaseDateLabel(
  airDate?: string | null,
  releaseYear?: number | null,
): string {
  if (airDate) {
    const date = new Date(airDate);
    if (!Number.isNaN(date.getTime())) {
      try {
        return new Intl.DateTimeFormat('es-ES', {
          day: '2-digit',
          month: 'short',
        }).format(date);
      } catch {
        return airDate;
      }
    }
  }
  return releaseYear ? `${releaseYear}` : 'Próximamente';
}

export function ageLabel(minAge?: number | null): string | null {
  if (minAge === null || minAge === undefined) {
    return null;
  }
  return minAge <= 0 ? 'TP' : `+${minAge}`;
}

const DEMOGRAPHIC_LABELS: Record<Demographic, string> = {
  SHOUNEN: 'Shōnen',
  SEINEN: 'Seinen',
  SHOJO: 'Shōjo',
  JOSEI: 'Josei',
  KODOMO: 'Kodomo',
  NONE: 'Sin demografía',
};

export function demographicLabel(demographic?: Demographic | null): string | null {
  if (!demographic) {
    return null;
  }
  return DEMOGRAPHIC_LABELS[demographic] ?? demographic;
}
