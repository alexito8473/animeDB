import { Injectable } from '@angular/core';

@Injectable({
  providedIn: 'root',
})
export class ApiService {
  private readonly baseUrl = 'http://192.168.18.121:8080/api';

  getBaseUrl(): string {
    return this.baseUrl;
  }
}
