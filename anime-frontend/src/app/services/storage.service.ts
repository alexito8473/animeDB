import { HttpClient, HttpParams } from '@angular/common/http';
import { inject, Injectable } from '@angular/core';
import { Observable } from 'rxjs';

import { StorageEntry, StorageUploadResponse } from '../models/storage.model';
import { ApiService } from './api.service';

@Injectable({
  providedIn: 'root',
})
export class StorageService {
  private readonly http = inject(HttpClient);
  private readonly api = inject(ApiService);

  private get endpoint(): string {
    return `${this.api.getBaseUrl()}/admin/storage`;
  }

  list(path = ''): Observable<StorageEntry[]> {
    return this.http.get<StorageEntry[]>(this.endpoint, {
      params: new HttpParams().set('path', path),
    });
  }

  createFolder(path: string): Observable<StorageEntry> {
    return this.http.post<StorageEntry>(`${this.endpoint}/folders`, { path });
  }

  upload(
    path: string,
    file: File,
    overwrite = false,
  ): Observable<StorageUploadResponse> {
    const form = new FormData();
    form.append('file', file);

    return this.http.post<StorageUploadResponse>(`${this.endpoint}/upload`, form, {
      params: new HttpParams().set('path', path).set('overwrite', overwrite),
    });
  }

  delete(path: string): Observable<void> {
    return this.http.delete<void>(this.endpoint, {
      params: new HttpParams().set('path', path),
    });
  }
}
