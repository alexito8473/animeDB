export interface Genre {
  id: number;
  name: string;
  slug: string;
  description?: string | null;
}

export interface GenreRequest {
  name: string;
  slug?: string;
  description?: string;
}
