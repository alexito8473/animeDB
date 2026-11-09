import { HttpClient, HttpParams } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';

import {
  MediaDetail,
  MediaRequest,
  MediaSummary,
  MediaType,
  PageResponse,
} from '../models/media.model';
import { ApiService } from './api.service';
import { Season } from '../models/season.model';

@Injectable({
  providedIn: 'root',
})
export class MediaService {
  private readonly http = inject(HttpClient);
  private readonly api = inject(ApiService);

  private get endpoint(): string {
    return `${this.api.getBaseUrl()}/media`;
  }

  getAll(options?: {
    search?: string;
    type?: MediaType;
    page?: number;
    size?: number;
    sort?: string[];
  }): Observable<PageResponse<MediaSummary>> {
    let params = new HttpParams().set('page', options?.page ?? 0).set('size', options?.size ?? 20);

    if (options?.search) {
      params = params.set('search', options.search);
    }

    if (options?.type) {
      params = params.set('type', options.type);
    }

    for (const sort of options?.sort ?? []) {
      params = params.append('sort', sort);
    }

    return this.http.get<PageResponse<MediaSummary>>(this.endpoint, { params });
  }

  getById(id: number): Observable<MediaDetail> {
    return this.http.get<MediaDetail>(`${this.endpoint}/${id}`);
  }

  getBySlug(slug: string): Observable<MediaDetail> {
    return this.http.get<MediaDetail>(`${this.endpoint}/slug/${encodeURIComponent(slug)}`);
  }

  create(data: MediaRequest): Observable<MediaDetail> {
    return this.http.post<MediaDetail>(this.endpoint, data);
  }

  update(id: number, data: MediaRequest): Observable<MediaDetail> {
    return this.http.put<MediaDetail>(`${this.endpoint}/${id}`, data);
  }

  getSeasons(mediaId: number): Observable<Season[]> {
    return this.http.get<Season[]>(`${this.endpoint}/${mediaId}/seasons`);
  }
}
