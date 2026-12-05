import { VideoSource } from './video.model';

export type EpisodeStatus = 'ACTIVE' | 'INACTIVE' | 'UPCOMING';

export interface Episode {
  id: number;
  episodeNumber: number;
  title: string;
  synopsis?: string | null;
  durationSeconds?: number | null;
  airDate?: string | null;
  status: EpisodeStatus;
  thumbnailUrl?: string | null;
  videos: VideoSource[];
}

export interface EpisodeSummary {
  id: number;
  episodeNumber: number;
  title: string;
  synopsis?: string | null;
  durationSeconds?: number | null;
  airDate?: string | null;
  status: EpisodeStatus;
  thumbnailUrl?: string | null;
  videoCount: number;
}

export interface EpisodeRequest {
  episodeNumber: number;
  title: string;
  synopsis?: string;
  durationSeconds?: number;
  airDate?: string;
  status?: EpisodeStatus;
}
