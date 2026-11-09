export interface Episode {
  id: number;
  seasonId: number;
  episodeNumber: number;
  title: string;
  synopsis?: string;
  durationSeconds?: number;
  airDate?: string;
  status: string;
}

export interface EpisodeRequest {
  seasonId: number;
  episodeNumber: number;
  title: string;
  synopsis?: string;
  durationSeconds?: number;
  airDate?: string;
  status: string;
}
