export interface Season {
  id: number;
  mediaId: number;
  seasonNumber: number;
  title?: string;
  synopsis?: string;
  releaseYear?: number;
}

export interface SeasonRequest {
  mediaId: number;
  seasonNumber: number;
  title?: string;
  synopsis?: string;
  releaseYear?: number;
}
