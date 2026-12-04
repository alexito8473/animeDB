export type SourceType = 'URL' | 'LOCAL';

export type SubtitleFormat = 'SRT' | 'VTT' | 'ASS' | 'SSA';

export interface Subtitle {
  id: number;
  languageCode: string;
  label?: string | null;
  format: SubtitleFormat;
  url: string;
  defaultSubtitle: boolean;
}

export interface VideoSource {
  id: number;
  label?: string | null;
  sourceType: SourceType;
  quality?: string | null;
  audioLanguage?: string | null;
  mimeType?: string | null;
  primary: boolean;
  streamUrl: string;
  durationSeconds?: number | null;
  sizeBytes?: number | null;
  subtitles: Subtitle[];
}

export interface VideoSourceRequest {
  label?: string;
  sourceType: SourceType;
  url: string;
  mimeType?: string;
  quality?: string;
  audioLanguage?: string;
  primary?: boolean;
  sizeBytes?: number;
  durationSeconds?: number;
}

export interface SubtitleRequest {
  languageCode: string;
  label?: string;
  format: SubtitleFormat;
  url: string;
  defaultSubtitle?: boolean;
}
