export type MediaType = 'MOVIE' | 'ANIME' | 'SERIES' | 'OVA' | 'SPECIAL';

export type MediaStatus = 'ACTIVE' | 'INACTIVE' | 'FINISHED' | 'ONGOING';

export interface MediaSummary {
  id: number;
  title: string;
  slug: string;
  mediaType: MediaType;
  releaseYear?: number;
  status: MediaStatus;
}

export interface MediaDetail extends MediaSummary {
  synopsis?: string;
}

export interface MediaRequest {
  mediaType: MediaType;
  title: string;
  slug: string;
  synopsis?: string;
  releaseYear?: number;
  status: MediaStatus;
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
