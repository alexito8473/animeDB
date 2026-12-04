import { HttpClient } from '@angular/common/http';
import { inject, Injectable } from '@angular/core';
import { Observable } from 'rxjs';

import { Episode } from '../models/episode.model';
import { Season, SeasonRequest } from '../models/season.model';
import { ApiService } from './api.service';

@Injectable({
  providedIn: 'root',
})
export class SeasonService {
  private readonly http = inject(HttpClient);
  private readonly api = inject(ApiService);

  getBySlug(slug: string, seasonNumber: number): Observable<Season> {
    return this.http.get<Season>(
      `${this.api.getBaseUrl()}/media/${encodeURIComponent(slug)}/seasons/${seasonNumber}`,
    );
  }

  getEpisodes(slug: string, seasonNumber: number): Observable<Episode[]> {
    return this.http.get<Episode[]>(
      `${this.api.getBaseUrl()}/media/${encodeURIComponent(slug)}/seasons/${seasonNumber}/episodes`,
    );
  }

  create(mediaId: number, data: SeasonRequest): Observable<Season> {
    return this.http.post<Season>(`${this.api.getBaseUrl()}/admin/media/${mediaId}/seasons`, data);
  }

  update(id: number, data: SeasonRequest): Observable<Season> {
    return this.http.put<Season>(`${this.api.getBaseUrl()}/admin/seasons/${id}`, data);
  }

  delete(id: number): Observable<void> {
    return this.http.delete<void>(`${this.api.getBaseUrl()}/admin/seasons/${id}`);
  }
}
