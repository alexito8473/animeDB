import { HttpClient } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';

import { Episode, EpisodeRequest } from '../models/episode.model';
import { ApiService } from './api.service';

@Injectable({
  providedIn: 'root',
})
export class EpisodeService {
  private readonly http = inject(HttpClient);
  private readonly api = inject(ApiService);

  private get endpoint(): string {
    return `${this.api.getBaseUrl()}/episodes`;
  }

  getById(id: number): Observable<Episode> {
    return this.http.get<Episode>(`${this.endpoint}/${id}`);
  }

  getBySeasonId(seasonId: number): Observable<Episode[]> {
    return this.http.get<Episode[]>(`${this.api.getBaseUrl()}/seasons/${seasonId}/episodes`);
  }

  create(data: EpisodeRequest): Observable<Episode> {
    return this.http.post<Episode>(this.endpoint, data);
  }

  update(id: number, data: EpisodeRequest): Observable<Episode> {
    return this.http.put<Episode>(`${this.endpoint}/${id}`, data);
  }

  delete(id: number): Observable<void> {
    return this.http.delete<void>(`${this.endpoint}/${id}`);
  }

  getStreamingUrl(slug: string): string {
    return `${this.api.getBaseUrl()}/streaming/${encodeURIComponent(slug)}`;
  }
}
