import { HttpClient } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';

import { Season, SeasonRequest } from '../models/season.model';
import { Episode } from '../models/episode.model';
import { ApiService } from './api.service';

@Injectable({
  providedIn: 'root',
})
export class SeasonService {
  private readonly http = inject(HttpClient);
  private readonly api = inject(ApiService);

  private get endpoint(): string {
    return `${this.api.getBaseUrl()}/seasons`;
  }

  getById(id: number): Observable<Season> {
    return this.http.get<Season>(`${this.endpoint}/${id}`);
  }

  getByMediaId(mediaId: number): Observable<Season[]> {
    return this.http.get<Season[]>(`${this.api.getBaseUrl()}/media/${mediaId}/seasons`);
  }

  getEpisodes(seasonId: number): Observable<Episode[]> {
    return this.http.get<Episode[]>(`${this.endpoint}/${seasonId}/episodes`);
  }

  create(data: SeasonRequest): Observable<Season> {
    return this.http.post<Season>(this.endpoint, data);
  }

  update(id: number, data: SeasonRequest): Observable<Season> {
    return this.http.put<Season>(`${this.endpoint}/${id}`, data);
  }

  delete(id: number): Observable<void> {
    return this.http.delete<void>(`${this.endpoint}/${id}`);
  }
}
