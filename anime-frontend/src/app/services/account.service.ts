import { HttpClient, HttpParams } from '@angular/common/http';
import { computed, inject, Injectable, signal } from '@angular/core';
import { catchError, Observable, of, shareReplay, switchMap, tap } from 'rxjs';

import {
  AccountChangePasswordRequest,
  AccountLoginRequest,
  AccountRegisterRequest,
  AccountSession,
  AccountSummary,
  MediaUserState,
  ProgressRequest,
  RatedMedia,
  Recommendation,
  WatchProgress,
} from '../models/account.model';
import { MediaSummary } from '../models/media.model';
import {
  QrLoginApproveResponse,
  QrLoginPollRequest,
  QrLoginPollResponse,
  QrLoginStartResponse,
} from '../models/qr-login.model';
import { ApiService } from './api.service';

/**
 * Cuenta de usuario pública. La sesión vive en su propia cookie HttpOnly y la
 * valida el backend; este servicio solo mantiene el estado de la interfaz.
 */
@Injectable({
  providedIn: 'root',
})
export class AccountService {
  private readonly http = inject(HttpClient);
  private readonly api = inject(ApiService);

  private readonly sessionState = signal<AccountSession | null>(null);
  private readonly loadedState = signal(false);

  private sessionRequest$: Observable<AccountSession | null> | null = null;
  private csrfRequest$: Observable<unknown> | null = null;

  readonly session = this.sessionState.asReadonly();
  readonly loaded = this.loadedState.asReadonly();
  readonly authenticated = computed(() => this.sessionState() !== null);
  readonly mustChangePassword = computed(
    () => this.sessionState()?.mustChangePassword === true,
  );

  private get accountEndpoint(): string {
    return `${this.api.getBaseUrl()}/account`;
  }

  private get authEndpoint(): string {
    return `${this.api.getBaseUrl()}/account/auth`;
  }

  /** El token CSRF es el mismo para el panel y para la cuenta pública. */
  ensureCsrf(): Observable<unknown> {
    if (!this.csrfRequest$) {
      this.csrfRequest$ = this.http.get(`${this.api.getBaseUrl()}/auth/csrf`).pipe(
        catchError(() => {
          // Permitir reintentar en el siguiente envío si la red falló.
          this.csrfRequest$ = null;
          return of(null);
        }),
        shareReplay(1),
      );
    }
    return this.csrfRequest$;
  }

  ensureSession(force = false): Observable<AccountSession | null> {
    if (this.loadedState() && !force) {
      return of(this.sessionState());
    }
    if (!this.sessionRequest$ || force) {
      this.sessionRequest$ = this.http
        .get<AccountSession>(`${this.authEndpoint}/me`)
        .pipe(
          tap((session) => {
            this.sessionState.set(session);
            this.loadedState.set(true);
          }),
          catchError(() => {
            this.sessionState.set(null);
            this.loadedState.set(true);
            return of(null);
          }),
          shareReplay(1),
        );
    }
    return this.sessionRequest$;
  }

  login(payload: AccountLoginRequest): Observable<AccountSession> {
    return this.http.post<AccountSession>(`${this.authEndpoint}/login`, payload).pipe(
      tap((session) => this.storeSession(session)),
    );
  }

  registerAccount(payload: AccountRegisterRequest): Observable<AccountSession> {
    return this.http.post<AccountSession>(`${this.authEndpoint}/register`, payload).pipe(
      tap((session) => this.storeSession(session)),
    );
  }

  changePassword(
    currentPassword: string,
    newPassword: string,
  ): Observable<AccountSession> {
    const payload: AccountChangePasswordRequest = { currentPassword, newPassword };
    return this.http
      .post<AccountSession>(`${this.authEndpoint}/change-password`, payload)
      .pipe(tap((session) => this.storeSession(session)));
  }

  logout(): Observable<unknown> {
    return this.http.post(`${this.authEndpoint}/logout`, {}).pipe(
      tap(() => this.clearSession()),
      catchError(() => {
        this.clearSession();
        return of(null);
      }),
    );
  }

  // ============================================================
  // Inicio de sesión por QR
  // ============================================================

  startQrLogin(rememberMe: boolean): Observable<QrLoginStartResponse> {
    // El POST exige token CSRF: esperamos a que la cookie XSRF esté disponible
    // antes de pedir el ticket aunque el usuario active el modo QR al instante.
    return this.ensureCsrf().pipe(
      switchMap(() =>
        this.http.post<QrLoginStartResponse>(`${this.authEndpoint}/qr/start`, {
          rememberMe,
        }),
      ),
    );
  }

  /**
   * Consulta el ticket hasta que un móvil lo autoriza. Al confirmarse, el
   * backend crea la cookie de sesión en este dispositivo y guardamos la sesión
   * devuelta para que la interfaz continúe sin volver a pedir `/me`.
   */
  pollQrLogin(ticket: QrLoginPollRequest): Observable<QrLoginPollResponse<AccountSession>> {
    return this.http
      .post<QrLoginPollResponse<AccountSession>>(`${this.authEndpoint}/qr/poll`, ticket)
      .pipe(
        tap((result) => {
          if (result.status === 'CONFIRMED' && result.session) {
            this.storeSession(result.session);
          }
        }),
      );
  }

  approveQrLogin(qr: string): Observable<QrLoginApproveResponse> {
    return this.ensureCsrf().pipe(
      switchMap(() =>
        this.http.post<QrLoginApproveResponse>(`${this.authEndpoint}/qr/approve`, {
          qr: qr.trim(),
        }),
      ),
    );
  }

  clearSession(): void {
    this.sessionState.set(null);
    this.loadedState.set(true);
    this.sessionRequest$ = of(null);
  }

  // ============================================================
  // Estado por título
  // ============================================================

  getMediaState(slug: string): Observable<MediaUserState> {
    return this.http.get<MediaUserState>(
      `${this.accountEndpoint}/media/${encodeURIComponent(slug)}/state`,
    );
  }

  setFavorite(slug: string, favorite: boolean): Observable<MediaUserState> {
    return this.http.put<MediaUserState>(
      `${this.accountEndpoint}/media/${encodeURIComponent(slug)}/favorite`,
      { favorite },
    );
  }

  setRating(slug: string, rating: number | null): Observable<MediaUserState> {
    return this.http.put<MediaUserState>(
      `${this.accountEndpoint}/media/${encodeURIComponent(slug)}/rating`,
      { rating },
    );
  }

  setWatched(slug: string, watched: boolean): Observable<MediaUserState> {
    return this.http.put<MediaUserState>(
      `${this.accountEndpoint}/media/${encodeURIComponent(slug)}/watched`,
      { watched },
    );
  }

  setSeasonWatched(
    slug: string,
    seasonNumber: number,
    watched: boolean,
  ): Observable<MediaUserState> {
    return this.http.put<MediaUserState>(
      `${this.accountEndpoint}/media/${encodeURIComponent(slug)}/seasons/${seasonNumber}/watched`,
      { watched },
    );
  }

  setEpisodeWatched(episodeId: number, watched: boolean): Observable<MediaUserState> {
    return this.http.put<MediaUserState>(
      `${this.accountEndpoint}/episodes/${episodeId}/watched`,
      { watched },
    );
  }

  setEpisodeRating(episodeId: number, rating: number | null): Observable<MediaUserState> {
    return this.http.put<MediaUserState>(
      `${this.accountEndpoint}/episodes/${episodeId}/rating`,
      { rating },
    );
  }

  saveProgress(payload: ProgressRequest): Observable<MediaUserState> {
    return this.http.put<MediaUserState>(`${this.accountEndpoint}/progress`, payload);
  }

  // ============================================================
  // Panel del usuario
  // ============================================================

  summary(): Observable<AccountSummary> {
    return this.http.get<AccountSummary>(`${this.accountEndpoint}/summary`);
  }

  favorites(): Observable<MediaSummary[]> {
    return this.http.get<MediaSummary[]>(`${this.accountEndpoint}/favorites`);
  }

  ratings(): Observable<RatedMedia[]> {
    return this.http.get<RatedMedia[]>(`${this.accountEndpoint}/ratings`);
  }

  continueWatching(limit = 12): Observable<WatchProgress[]> {
    return this.http.get<WatchProgress[]>(`${this.accountEndpoint}/continue-watching`, {
      params: new HttpParams().set('limit', limit),
    });
  }

  history(limit = 50): Observable<WatchProgress[]> {
    return this.http.get<WatchProgress[]>(`${this.accountEndpoint}/history`, {
      params: new HttpParams().set('limit', limit),
    });
  }

  recommendations(limit = 18): Observable<Recommendation[]> {
    return this.http.get<Recommendation[]>(`${this.accountEndpoint}/recommendations`, {
      params: new HttpParams().set('limit', limit),
    });
  }

  private storeSession(session: AccountSession): void {
    this.sessionState.set(session);
    this.loadedState.set(true);
    this.sessionRequest$ = of(session);
  }
}
