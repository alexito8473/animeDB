import { Genre } from './genre.model';
import { Season } from './season.model';
import { VideoSource } from './video.model';

export type MediaCategory = 'ANIME' | 'CARTOON' | 'LIVE_ACTION' | 'OTHER';

export type MediaFormat = 'SERIES' | 'MOVIE' | 'OVA' | 'ONA' | 'SPECIAL' | 'SHORT';

export type MediaStatus = 'ONGOING' | 'FINISHED' | 'UPCOMING' | 'CANCELLED';

export type Demographic = 'SHOUNEN' | 'SEINEN' | 'SHOJO' | 'JOSEI' | 'KODOMO' | 'NONE';

export type ImageType = 'POSTER' | 'BACKDROP' | 'GALLERY' | 'THUMBNAIL' | 'AVATAR' | 'LOGO';

export interface ImageAsset {
  id: number;
  imageType: ImageType;
  url: string;
  width?: number | null;
  height?: number | null;
  altText?: string | null;
  sortOrder: number;
}

export interface MediaSummary {
  id: number;
  title: string;
  slug: string;
  category: MediaCategory;
  format: MediaFormat;
  status: MediaStatus;
  releaseYear?: number | null;
  minAge?: number | null;
  durationMinutes?: number | null;
  episodeDurationMinutes?: number | null;
  featured: boolean;
  posterUrl?: string | null;
  backdropUrl?: string | null;
}

export interface MediaDetail extends MediaSummary {
  originalTitle?: string | null;
  demographic?: Demographic | null;
  synopsis?: string | null;
  endYear?: number | null;
  country?: string | null;
  studio?: string | null;
  trailerUrl?: string | null;
  gallery: ImageAsset[];
  genres: Genre[];
  seasons: Season[];
  videos: VideoSource[];
  seasonCount: number;
  episodeCount: number;
}

export interface MediaRequest {
  category: MediaCategory;
  format: MediaFormat;
  title: string;
  originalTitle?: string;
  slug?: string;
  synopsis?: string;
  releaseYear?: number;
  endYear?: number;
  status?: MediaStatus;
  demographic?: Demographic;
  minAge?: number;
  durationMinutes?: number;
  episodeDurationMinutes?: number;
  country?: string;
  studio?: string;
  trailerUrl?: string;
  featured?: boolean;
  genreIds?: number[];
}

export interface PageResponse<T> {
  content: T[];
  totalPages: number;
  totalElements: number;
  size: number;
  number: number;
  numberOfElements: number;
  first: boolean;
  last: boolean;
  empty: boolean;
}
