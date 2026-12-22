import { MediaSummary } from './media.model';

/** Sesión de un usuario público; nunca se mezcla con la de administradores. */
export interface AccountSession {
  id: number;
  email: string;
  name: string;
  mustChangePassword: boolean;
  createdAt: string;
  lastLoginAt?: string | null;
}

export interface AccountChangePasswordRequest {
  currentPassword: string;
  newPassword: string;
}

export interface AccountRegisterRequest {
  email: string;
  password: string;
  name?: string;
  rememberMe?: boolean;
}

export interface AccountLoginRequest {
  email: string;
  password: string;
  rememberMe?: boolean;
}

export interface AccountSummary {
  accountId: number;
  name: string;
  email: string;
  favorites: number;
  mediaRatings: number;
  episodesCompleted: number;
  inProgress: number;
}

export interface EpisodeUserState {
  episodeId: number;
  episodeNumber: number;
  positionSeconds: number;
  durationSeconds?: number | null;
  completed: boolean;
  rating?: number | null;
}

export interface SeasonUserState {
  seasonNumber: number;
  watched: boolean;
}

export interface MediaUserState {
  mediaId: number;
  favorite: boolean;
  rating?: number | null;
  watched: boolean;
  positionSeconds: number;
  episodes: EpisodeUserState[];
  seasons: SeasonUserState[];
}

export interface WatchProgress {
  mediaId: number;
  mediaTitle: string;
  mediaSlug: string;
  posterUrl?: string | null;
  episodeId?: number | null;
  seasonNumber?: number | null;
  episodeNumber?: number | null;
  episodeTitle?: string | null;
  positionSeconds: number;
  durationSeconds?: number | null;
  completed: boolean;
  percent: number;
  updatedAt: string;
}

export interface RatedMedia {
  media: MediaSummary;
  rating: number;
  ratedAt: string;
}

export interface Recommendation {
  media: MediaSummary;
  score: number;
  matchedGenres: string[];
  reason: string;
}

export interface ProgressRequest {
  mediaId?: number;
  episodeId?: number;
  positionSeconds: number;
  durationSeconds?: number;
  completed?: boolean;
}
