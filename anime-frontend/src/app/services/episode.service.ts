import { HttpClient } from '@angular/common/http';
import { inject, Injectable } from '@angular/core';
import { Observable } from 'rxjs';

import { Episode, EpisodeRequest } from '../models/episode.model';
import { ApiService } from './api.service';

@Injectable({
  providedIn: 'root',
})
export class EpisodeService {
  private readonly http = inject(HttpClient);
  private readonly api = inject(ApiService);

  getByNumber(
    slug: string,
    seasonNumber: number,
    episodeNumber: number,
  ): Observable<Episode> {
    return this.http.get<Episode>(
      `${this.api.getBaseUrl()}/media/${encodeURIComponent(slug)}/seasons/${seasonNumber}/episodes/${episodeNumber}`,
    );
  }

  getBySeason(slug: string, seasonNumber: number): Observable<Episode[]> {
    return this.http.get<Episode[]>(
      `${this.api.getBaseUrl()}/media/${encodeURIComponent(slug)}/seasons/${seasonNumber}/episodes`,
    );
  }

  create(seasonId: number, data: EpisodeRequest): Observable<Episode> {
    return this.http.post<Episode>(
      `${this.api.getBaseUrl()}/admin/seasons/${seasonId}/episodes`,
      data,
    );
  }

  update(id: number, data: EpisodeRequest): Observable<Episode> {
    return this.http.put<Episode>(`${this.api.getBaseUrl()}/admin/episodes/${id}`, data);
  }

  delete(id: number): Observable<void> {
    return this.http.delete<void>(`${this.api.getBaseUrl()}/admin/episodes/${id}`);
  }
}
