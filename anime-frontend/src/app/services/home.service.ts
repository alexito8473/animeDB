import { HttpClient, HttpParams } from '@angular/common/http';
import { inject, Injectable } from '@angular/core';
import { Observable } from 'rxjs';

import { HomeFeed } from '../models/home.model';
import { ApiService } from './api.service';

@Injectable({
  providedIn: 'root',
})
export class HomeService {
  private readonly http = inject(HttpClient);
  private readonly api = inject(ApiService);

  getHome(limit = 12): Observable<HomeFeed> {
    return this.http.get<HomeFeed>(`${this.api.getBaseUrl()}/home`, {
      params: new HttpParams().set('limit', limit),
    });
  }
}
