import { HttpClient, HttpParams } from '@angular/common/http';
import { inject, Injectable } from '@angular/core';
import { Observable } from 'rxjs';

import {
  MediaCategory,
  MediaDetail,
  MediaFormat,
  MediaRequest,
  MediaStatus,
  MediaSummary,
  PageResponse,
} from '../models/media.model';
import { ApiService } from './api.service';

export interface MediaQueryOptions {
  search?: string;
  category?: MediaCategory;
  format?: MediaFormat;
  status?: MediaStatus;
  genre?: string;
  year?: number;
  featured?: boolean;
  page?: number;
  size?: number;
  sort?: string[];
}

@Injectable({
  providedIn: 'root',
})
export class MediaService {
  private readonly http = inject(HttpClient);
  private readonly api = inject(ApiService);

  private get endpoint(): string {
    return `${this.api.getBaseUrl()}/media`;
  }

  private get adminEndpoint(): string {
    return `${this.api.getBaseUrl()}/admin/media`;
  }

  getAll(options?: MediaQueryOptions): Observable<PageResponse<MediaSummary>> {
    let params = new HttpParams()
      .set('page', options?.page ?? 0)
      .set('size', options?.size ?? 20);

    if (options?.search?.trim()) {
      params = params.set('q', options.search.trim());
    }
    if (options?.category) {
      params = params.set('category', options.category);
    }
    if (options?.format) {
      params = params.set('format', options.format);
    }
    if (options?.status) {
      params = params.set('status', options.status);
    }
    if (options?.genre) {
      params = params.set('genre', options.genre);
    }
    if (options?.year) {
      params = params.set('year', options.year);
    }
    if (options?.featured !== undefined) {
      params = params.set('featured', options.featured);
    }

    for (const sort of options?.sort ?? []) {
      params = params.append('sort', sort);
    }

    return this.http.get<PageResponse<MediaSummary>>(this.endpoint, { params });
  }

  getFeatured(limit = 8): Observable<MediaSummary[]> {
    return this.http.get<MediaSummary[]>(`${this.endpoint}/featured`, {
      params: new HttpParams().set('limit', limit),
    });
  }

  getBySlug(slug: string): Observable<MediaDetail> {
    return this.http.get<MediaDetail>(`${this.endpoint}/${encodeURIComponent(slug)}`);
  }

  getById(id: number): Observable<MediaDetail> {
    return this.http.get<MediaDetail>(`${this.adminEndpoint}/${id}`);
  }

  create(data: MediaRequest): Observable<MediaDetail> {
    return this.http.post<MediaDetail>(this.adminEndpoint, data);
  }

  update(id: number, data: MediaRequest): Observable<MediaDetail> {
    return this.http.put<MediaDetail>(`${this.adminEndpoint}/${id}`, data);
  }

  delete(id: number): Observable<void> {
    return this.http.delete<void>(`${this.adminEndpoint}/${id}`);
  }
}
