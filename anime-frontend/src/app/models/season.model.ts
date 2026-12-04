import { Episode } from './episode.model';

export interface Season {
  id: number;
  seasonNumber: number;
  title?: string | null;
  synopsis?: string | null;
  releaseYear?: number | null;
  posterUrl?: string | null;
  backdropUrl?: string | null;
  episodeCount: number;
  episodes: Episode[];
}

export interface SeasonRequest {
  seasonNumber: number;
  title?: string;
  synopsis?: string;
  releaseYear?: number;
}
