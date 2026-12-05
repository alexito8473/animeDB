import { HttpClient } from '@angular/common/http';
import { inject, Injectable } from '@angular/core';
import { Observable } from 'rxjs';

import { Genre, GenreRequest } from '../models/genre.model';
import { ApiService } from './api.service';

@Injectable({
  providedIn: 'root',
})
export class GenreService {
  private readonly http = inject(HttpClient);
  private readonly api = inject(ApiService);

  private get endpoint(): string {
    return `${this.api.getBaseUrl()}/genres`;
  }

  private get adminEndpoint(): string {
    return `${this.api.getBaseUrl()}/admin/genres`;
  }

  getAll(): Observable<Genre[]> {
    return this.http.get<Genre[]>(this.endpoint);
  }

  create(data: GenreRequest): Observable<Genre> {
    return this.http.post<Genre>(this.adminEndpoint, data);
  }

  update(id: number, data: GenreRequest): Observable<Genre> {
    return this.http.put<Genre>(`${this.adminEndpoint}/${id}`, data);
  }

  delete(id: number): Observable<void> {
    return this.http.delete<void>(`${this.adminEndpoint}/${id}`);
  }
}
