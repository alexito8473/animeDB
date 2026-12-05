import { HttpClient, HttpParams } from '@angular/common/http';
import { inject, Injectable } from '@angular/core';
import { Observable } from 'rxjs';

import { ImageAsset, ImageType } from '../models/media.model';
import { ApiService } from './api.service';

export type ImageOwnerType = 'MEDIA' | 'SEASON' | 'EPISODE' | 'PROFILE';

@Injectable({
  providedIn: 'root',
})
export class ImageService {
  private readonly http = inject(HttpClient);
  private readonly api = inject(ApiService);

  private get endpoint(): string {
    return `${this.api.getBaseUrl()}/admin/images`;
  }

  list(ownerType: ImageOwnerType, ownerId: number): Observable<ImageAsset[]> {
    const params = new HttpParams()
      .set('ownerType', ownerType)
      .set('ownerId', ownerId);

    return this.http.get<ImageAsset[]>(this.endpoint, { params });
  }

  upload(
    ownerType: ImageOwnerType,
    ownerId: number,
    imageType: ImageType,
    file: File,
    altText?: string,
    sortOrder?: number,
  ): Observable<ImageAsset> {
    const form = new FormData();
    form.append('ownerType', ownerType);
    form.append('ownerId', String(ownerId));
    form.append('imageType', imageType);
    form.append('file', file);

    if (altText?.trim()) {
      form.append('altText', altText.trim());
    }
    if (sortOrder !== undefined) {
      form.append('sortOrder', String(sortOrder));
    }

    return this.http.post<ImageAsset>(this.endpoint, form);
  }

  delete(id: number): Observable<void> {
    return this.http.delete<void>(`${this.endpoint}/${id}`);
  }
}
