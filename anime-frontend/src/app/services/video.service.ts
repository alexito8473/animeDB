import { HttpClient, HttpParams } from '@angular/common/http';
import { inject, Injectable } from '@angular/core';
import { Observable } from 'rxjs';

import {
  Subtitle,
  SubtitleFormat,
  SubtitleRequest,
  VideoSource,
  VideoSourceRequest,
} from '../models/video.model';
import { ApiService } from './api.service';

export interface VideoUploadOptions {
  label?: string;
  quality?: string;
  audioLanguage?: string;
  primary?: boolean;
  overwrite?: boolean;
}

@Injectable({
  providedIn: 'root',
})
export class VideoService {
  private readonly http = inject(HttpClient);
  private readonly api = inject(ApiService);

  private get endpoint(): string {
    return `${this.api.getBaseUrl()}/admin`;
  }

  createForMedia(mediaId: number, data: VideoSourceRequest): Observable<VideoSource> {
    return this.http.post<VideoSource>(`${this.endpoint}/media/${mediaId}/videos`, data);
  }

  createForEpisode(episodeId: number, data: VideoSourceRequest): Observable<VideoSource> {
    return this.http.post<VideoSource>(`${this.endpoint}/episodes/${episodeId}/videos`, data);
  }

  uploadForMedia(
    mediaId: number,
    file: File,
    options: VideoUploadOptions = {},
  ): Observable<VideoSource> {
    return this.http.post<VideoSource>(
      `${this.endpoint}/media/${mediaId}/videos/upload`,
      this.videoForm(file),
      { params: this.videoParams(options) },
    );
  }

  uploadForEpisode(
    episodeId: number,
    file: File,
    options: VideoUploadOptions = {},
  ): Observable<VideoSource> {
    return this.http.post<VideoSource>(
      `${this.endpoint}/episodes/${episodeId}/videos/upload`,
      this.videoForm(file),
      { params: this.videoParams(options) },
    );
  }

  update(id: number, data: VideoSourceRequest): Observable<VideoSource> {
    return this.http.put<VideoSource>(`${this.endpoint}/videos/${id}`, data);
  }

  delete(id: number): Observable<void> {
    return this.http.delete<void>(`${this.endpoint}/videos/${id}`);
  }

  addSubtitle(
    videoSourceId: number,
    data: SubtitleRequest,
  ): Observable<Subtitle> {
    return this.http.post<Subtitle>(
      `${this.endpoint}/videos/${videoSourceId}/subtitles`,
      data,
    );
  }

  uploadSubtitle(
    videoSourceId: number,
    file: File,
    languageCode: string,
    label?: string,
    defaultSubtitle = false,
  ): Observable<Subtitle> {
    const form = new FormData();
    form.append('file', file);

    return this.http.post<Subtitle>(
      `${this.endpoint}/videos/${videoSourceId}/subtitles/upload`,
      form,
      {
        params: new HttpParams()
          .set('languageCode', languageCode)
          .set('label', label ?? '')
          .set('defaultSubtitle', defaultSubtitle),
      },
    );
  }

  deleteSubtitle(id: number): Observable<void> {
    return this.http.delete<void>(`${this.endpoint}/subtitles/${id}`);
  }

  formatLabel(format: SubtitleFormat): string {
    return format;
  }

  private videoForm(file: File): FormData {
    const form = new FormData();
    form.append('file', file);
    return form;
  }

  private videoParams(options: VideoUploadOptions): HttpParams {
    let params = new HttpParams()
      .set('overwrite', options.overwrite ?? false);

    if (options.label?.trim()) {
      params = params.set('label', options.label.trim());
    }
    if (options.quality?.trim()) {
      params = params.set('quality', options.quality.trim());
    }
    if (options.audioLanguage?.trim()) {
      params = params.set('audioLanguage', options.audioLanguage.trim());
    }
    if (options.primary !== undefined) {
      params = params.set('primary', options.primary);
    }

    return params;
  }
}
