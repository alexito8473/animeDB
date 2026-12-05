import { HttpClient, HttpParams } from '@angular/common/http';
import { inject, Injectable } from '@angular/core';
import { Observable } from 'rxjs';

import { Episode, EpisodeRequest, EpisodeSummary } from '../models/episode.model';
import { PageResponse } from '../models/media.model';
import { Season, SeasonRequest } from '../models/season.model';
import { ApiService } from './api.service';

@Injectable({
  providedIn: 'root',
})
export class SeasonService {
  private readonly http = inject(HttpClient);
  private readonly api = inject(ApiService);

  private get publicEndpoint(): string {
    return `${this.api.getBaseUrl()}/media`;
  }

  private get adminEndpoint(): string {
    return `${this.api.getBaseUrl()}/admin`;
  }

  getBySlug(slug: string, seasonNumber: number): Observable<Season> {
    return this.http.get<Season>(
      `${this.publicEndpoint}/${encodeURIComponent(slug)}/seasons/${seasonNumber}`,
    );
  }

  getEpisodes(slug: string, seasonNumber: number): Observable<Episode[]> {
    return this.http.get<Episode[]>(
      `${this.publicEndpoint}/${encodeURIComponent(slug)}/seasons/${seasonNumber}/episodes`,
    );
  }

  getEpisodePage(
    slug: string,
    seasonNumber: number,
    page = 0,
    size = 24,
    search?: string,
  ): Observable<PageResponse<EpisodeSummary>> {
    let params = new HttpParams()
      .set('page', page)
      .set('size', size)
      .set('sort', 'episodeNumber,asc');

    if (search?.trim()) {
      params = params.set('q', search.trim());
    }

    return this.http.get<PageResponse<EpisodeSummary>>(
      `${this.publicEndpoint}/${encodeURIComponent(slug)}/seasons/${seasonNumber}/episodes/page`,
      { params },
    );
  }

  getEpisode(
    slug: string,
    seasonNumber: number,
    episodeNumber: number,
  ): Observable<Episode> {
    return this.http.get<Episode>(
      `${this.publicEndpoint}/${encodeURIComponent(slug)}/seasons/${seasonNumber}/episodes/${episodeNumber}`,
    );
  }

  // ============================================================
  // ADMIN
  // ============================================================

  getById(id: number): Observable<Season> {
    return this.http.get<Season>(`${this.adminEndpoint}/seasons/${id}`);
  }

  getEpisodePageById(
    seasonId: number,
    page = 0,
    size = 24,
    search?: string,
  ): Observable<PageResponse<EpisodeSummary>> {
    let params = new HttpParams()
      .set('page', page)
      .set('size', size)
      .set('sort', 'episodeNumber,asc');

    if (search?.trim()) {
      params = params.set('q', search.trim());
    }

    return this.http.get<PageResponse<EpisodeSummary>>(
      `${this.adminEndpoint}/seasons/${seasonId}/episodes`,
      { params },
    );
  }

  getEpisodeById(id: number): Observable<Episode> {
    return this.http.get<Episode>(`${this.adminEndpoint}/episodes/${id}`);
  }

  create(mediaId: number, data: SeasonRequest): Observable<Season> {
    return this.http.post<Season>(`${this.adminEndpoint}/media/${mediaId}/seasons`, data);
  }

  update(id: number, data: SeasonRequest): Observable<Season> {
    return this.http.put<Season>(`${this.adminEndpoint}/seasons/${id}`, data);
  }

  delete(id: number): Observable<void> {
    return this.http.delete<void>(`${this.adminEndpoint}/seasons/${id}`);
  }

  createEpisode(seasonId: number, data: EpisodeRequest): Observable<Episode> {
    return this.http.post<Episode>(
      `${this.adminEndpoint}/seasons/${seasonId}/episodes`,
      data,
    );
  }

  updateEpisode(id: number, data: EpisodeRequest): Observable<Episode> {
    return this.http.put<Episode>(`${this.adminEndpoint}/episodes/${id}`, data);
  }

  deleteEpisode(id: number): Observable<void> {
    return this.http.delete<void>(`${this.adminEndpoint}/episodes/${id}`);
  }
}
