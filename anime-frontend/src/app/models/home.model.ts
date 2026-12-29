import { MediaSummary } from './media.model';

export type UpcomingReleaseType = 'MEDIA' | 'EPISODE';

export interface CatalogStats {
  total: number;
  anime: number;
  series: number;
  movies: number;
  others: number;
}

export interface LatestSeason {
  mediaId: number;
  mediaSlug: string;
  mediaTitle: string;
  seasonNumber: number;
  seasonTitle?: string | null;
  posterUrl?: string | null;
  backdropUrl?: string | null;
  releaseYear?: number | null;
  episodeCount: number;
}

export interface LatestEpisode {
  mediaId: number;
  mediaSlug: string;
  mediaTitle: string;
  seasonNumber: number;
  episodeNumber: number;
  title: string;
  thumbnailUrl?: string | null;
  backdropUrl?: string | null;
  posterUrl?: string | null;
  durationSeconds?: number | null;
  airDate?: string | null;
  videoCount: number;
}

export interface UpcomingRelease {
  type: UpcomingReleaseType;
  mediaId: number;
  mediaSlug: string;
  mediaTitle: string;
  seasonNumber?: number | null;
  episodeNumber?: number | null;
  title: string;
  imageUrl?: string | null;
  backdropUrl?: string | null;
  airDate?: string | null;
  releaseYear?: number | null;
}

export interface HomeFeed {
  recent: MediaSummary[];
  latestSeasons: LatestSeason[];
  latestEpisodes: LatestEpisode[];
  upcoming: UpcomingRelease[];
  stats: CatalogStats;
}
