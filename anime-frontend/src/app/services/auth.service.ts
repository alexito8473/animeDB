import { HttpClient, HttpParams } from '@angular/common/http';
import { computed, inject, Injectable, signal } from '@angular/core';
import { Router } from '@angular/router';
import { catchError, Observable, of, shareReplay, switchMap, tap } from 'rxjs';

import {
  AccountSummary,
  RatedMedia,
  WatchProgress,
} from '../models/account.model';
import {
  AdminAccountDetail,
  AdminAccountPage,
  AdminAccountPasswordResetRequest,
  AdminAccountPasswordResetResponse,
  AdminAccountQueryOptions,
  AdminAccountUpdateRequest,
  AdminPage,
  AdminQueryOptions,
  AdminRole,
  AdminSession,
  AdminSummary,
  AuditPage,
  AuditQueryOptions,
  BootstrapStatus,
  CreateAdminRequest,
  LoginRequest,
  OneTimePasswordResponse,
  RegisterPrimaryRequest,
  UpdateAdminRequest,
} from '../models/admin.model';
import { MediaSummary } from '../models/media.model';
import {
  QrLoginApproveResponse,
  QrLoginPollRequest,
  QrLoginPollResponse,
  QrLoginStartResponse,
} from '../models/qr-login.model';
import { ApiService } from './api.service';

@Injectable({
  providedIn: 'root',
})
export class AuthService {
  private readonly http = inject(HttpClient);
  private readonly api = inject(ApiService);
  private readonly router = inject(Router);

  private readonly sessionState = signal<AdminSession | null>(null);
  private readonly loadedState = signal(false);
  private readonly bootstrapState = signal<BootstrapStatus | null>(null);
  private sessionRequest$: Observable<AdminSession | null> | null = null;
  private csrfRequest$: Observable<unknown> | null = null;

  readonly session = this.sessionState.asReadonly();
  readonly loaded = this.loadedState.asReadonly();
  readonly bootstrapStatus = this.bootstrapState.asReadonly();

  readonly authenticated = computed(() => this.sessionState() !== null);
  readonly mustChangePassword = computed(
    () => this.sessionState()?.mustChangePassword === true,
  );

  private get endpoint(): string {
    return `${this.api.getBaseUrl()}/auth`;
  }

  private get adminEndpoint(): string {
    return `${this.api.getBaseUrl()}/admin`;
  }

  private get accountsEndpoint(): string {
    return `${this.api.getBaseUrl()}/admin/accounts`;
  }

  /**
   * Recupera la cookie CSRF y el estado de la sesión. Es idempotente y se puede
   * llamar desde cualquier página pública de autenticación.
   */
  ensureCsrf(): Observable<unknown> {
    if (!this.csrfRequest$) {
      this.csrfRequest$ = this.http.get(`${this.endpoint}/csrf`).pipe(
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

  ensureSession(force = false): Observable<AdminSession | null> {
    if (this.loadedState() && !force) {
      return of(this.sessionState());
    }
    if (!this.sessionRequest$ || force) {
      this.sessionRequest$ = this.http
        .get<AdminSession>(`${this.endpoint}/me`)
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

  loadBootstrapStatus(): Observable<BootstrapStatus> {
    return this.http
      .get<BootstrapStatus>(`${this.endpoint}/bootstrap-status`)
      .pipe(tap((status) => this.bootstrapState.set(status)));
  }

  login(credentials: LoginRequest): Observable<AdminSession> {
    return this.http
      .post<AdminSession>(`${this.endpoint}/login`, credentials)
      .pipe(
        tap((session) => {
          this.sessionState.set(session);
          this.loadedState.set(true);
          this.sessionRequest$ = of(session);
        }),
      );
  }

  logout(): Observable<unknown> {
    return this.http.post(`${this.endpoint}/logout`, {}).pipe(
      tap(() => this.clearSession()),
      catchError(() => {
        this.clearSession();
        return of(null);
      }),
    );
  }

  changePassword(currentPassword: string, newPassword: string): Observable<AdminSession> {
    return this.http
      .post<AdminSession>(`${this.endpoint}/change-password`, {
        currentPassword,
        newPassword,
      })
      .pipe(
        tap((session) => {
          this.sessionState.set(session);
          this.sessionRequest$ = of(session);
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
        this.http.post<QrLoginStartResponse>(`${this.endpoint}/qr/start`, {
          rememberMe,
        }),
      ),
    );
  }

  /**
   * Consulta el ticket hasta que un móvil autoriza el acceso. Al confirmarse,
   * el backend crea la sesión de administración en este dispositivo y guardamos
   * la sesión devuelta en el estado global.
   */
  pollQrLogin(ticket: QrLoginPollRequest): Observable<QrLoginPollResponse<AdminSession>> {
    return this.http
      .post<QrLoginPollResponse<AdminSession>>(`${this.endpoint}/qr/poll`, ticket)
      .pipe(
        tap((result) => {
          if (result.status === 'CONFIRMED' && result.session) {
            this.sessionState.set(result.session);
            this.loadedState.set(true);
            this.sessionRequest$ = of(result.session);
          }
        }),
      );
  }

  approveQrLogin(qr: string): Observable<QrLoginApproveResponse> {
    return this.ensureCsrf().pipe(
      switchMap(() =>
        this.http.post<QrLoginApproveResponse>(`${this.endpoint}/qr/approve`, {
          qr: qr.trim(),
        }),
      ),
    );
  }

  forgotPassword(email: string): Observable<{ message: string }> {
    return this.http.post<{ message: string }>(`${this.endpoint}/forgot-password`, {
      email,
    });
  }

  resetPassword(token: string, newPassword: string): Observable<{ message: string }> {
    return this.http.post<{ message: string }>(`${this.endpoint}/reset-password`, {
      token,
      newPassword,
    });
  }

  registerPrimary(payload: RegisterPrimaryRequest): Observable<OneTimePasswordResponse> {
    return this.http.post<OneTimePasswordResponse>(
      `${this.endpoint}/register-primary`,
      payload,
    );
  }

  hasPermission(permission: string): boolean {
    return this.sessionState()?.permissions?.includes(permission) ?? false;
  }

  hasAnyPermission(permissions: string[]): boolean {
    return permissions.some((permission) => this.hasPermission(permission));
  }

  isSuperAdmin(): boolean {
    return this.sessionState()?.roleCode === 'SUPER_ADMIN';
  }

  isPrimary(): boolean {
    return this.sessionState()?.roleCode === 'ADMIN_PRIMARY';
  }

  clearSession(): void {
    this.sessionState.set(null);
    this.loadedState.set(true);
    this.sessionRequest$ = of(null);
  }

  // ============================================================
  // Administradores
  // ============================================================

  listAdmins(options?: AdminQueryOptions): Observable<AdminPage> {
    let params = new HttpParams()
      .set('page', options?.page ?? 0)
      .set('size', options?.size ?? 20);

    if (options?.search?.trim()) {
      params = params.set('search', options.search.trim());
    }
    if (options?.role) {
      params = params.set('role', options.role);
    }
    if (options?.active !== undefined) {
      params = params.set('active', options.active);
    }

    return this.http.get<AdminPage>(`${this.adminEndpoint}/admins`, { params });
  }

  listRoles(): Observable<AdminRole[]> {
    return this.http.get<AdminRole[]>(`${this.adminEndpoint}/admins/roles`);
  }

  getAdmin(id: number): Observable<AdminSummary> {
    return this.http.get<AdminSummary>(`${this.adminEndpoint}/admins/${id}`);
  }

  createAdmin(payload: CreateAdminRequest): Observable<OneTimePasswordResponse> {
    return this.http.post<OneTimePasswordResponse>(`${this.adminEndpoint}/admins`, payload);
  }

  updateAdmin(id: number, payload: UpdateAdminRequest): Observable<AdminSummary> {
    return this.http.put<AdminSummary>(`${this.adminEndpoint}/admins/${id}`, payload);
  }

  activateAdmin(id: number): Observable<AdminSummary> {
    return this.http.post<AdminSummary>(`${this.adminEndpoint}/admins/${id}/activate`, {});
  }

  deactivateAdmin(id: number): Observable<AdminSummary> {
    return this.http.post<AdminSummary>(`${this.adminEndpoint}/admins/${id}/deactivate`, {});
  }

  resetAdminPassword(
    id: number,
    mustChangePassword: boolean,
  ): Observable<OneTimePasswordResponse> {
    return this.http.post<OneTimePasswordResponse>(
      `${this.adminEndpoint}/admins/${id}/reset-password`,
      { mustChangePassword },
    );
  }

  // ============================================================
  // Cuentas de usuario
  // ============================================================

  listAccounts(options?: AdminAccountQueryOptions): Observable<AdminAccountPage> {
    let params = new HttpParams()
      .set('page', options?.page ?? 0)
      .set('size', options?.size ?? 20);

    if (options?.search?.trim()) {
      params = params.set('search', options.search.trim());
    }
    if (options?.status) {
      params = params.set('status', options.status);
    }

    return this.http.get<AdminAccountPage>(this.accountsEndpoint, { params });
  }

  getAccount(id: number): Observable<AdminAccountDetail> {
    return this.http.get<AdminAccountDetail>(`${this.accountsEndpoint}/${id}`);
  }

  updateAccount(
    id: number,
    payload: AdminAccountUpdateRequest,
  ): Observable<AdminAccountDetail> {
    return this.http.put<AdminAccountDetail>(`${this.accountsEndpoint}/${id}`, payload);
  }

  suspendAccount(id: number): Observable<AdminAccountDetail> {
    return this.http.post<AdminAccountDetail>(`${this.accountsEndpoint}/${id}/suspend`, {});
  }

  reactivateAccount(id: number): Observable<AdminAccountDetail> {
    return this.http.post<AdminAccountDetail>(`${this.accountsEndpoint}/${id}/reactivate`, {});
  }

  deleteAccount(id: number): Observable<AdminAccountDetail> {
    return this.http.delete<AdminAccountDetail>(`${this.accountsEndpoint}/${id}`);
  }

  resetAccountPassword(
    id: number,
    payload: AdminAccountPasswordResetRequest,
  ): Observable<AdminAccountPasswordResetResponse> {
    return this.http.post<AdminAccountPasswordResetResponse>(
      `${this.accountsEndpoint}/${id}/reset-password`,
      payload,
    );
  }

  forceAccountPasswordChange(
    id: number,
    mustChangePassword: boolean,
  ): Observable<AdminAccountDetail> {
    return this.http.post<AdminAccountDetail>(
      `${this.accountsEndpoint}/${id}/force-password-change`,
      { mustChangePassword },
    );
  }

  revokeAccountSessions(id: number): Observable<AdminAccountDetail> {
    return this.http.post<AdminAccountDetail>(
      `${this.accountsEndpoint}/${id}/revoke-sessions`,
      {},
    );
  }

  accountSummary(id: number): Observable<AccountSummary> {
    return this.http.get<AccountSummary>(`${this.accountsEndpoint}/${id}/summary`);
  }

  accountFavorites(id: number): Observable<MediaSummary[]> {
    return this.http.get<MediaSummary[]>(`${this.accountsEndpoint}/${id}/favorites`);
  }

  accountRatings(id: number): Observable<RatedMedia[]> {
    return this.http.get<RatedMedia[]>(`${this.accountsEndpoint}/${id}/ratings`);
  }

  accountHistory(id: number, limit = 50): Observable<WatchProgress[]> {
    return this.http.get<WatchProgress[]>(`${this.accountsEndpoint}/${id}/history`, {
      params: new HttpParams().set('limit', limit),
    });
  }

  accountContinueWatching(id: number, limit = 12): Observable<WatchProgress[]> {
    return this.http.get<WatchProgress[]>(`${this.accountsEndpoint}/${id}/continue-watching`, {
      params: new HttpParams().set('limit', limit),
    });
  }

  // ============================================================
  // Auditoría
  // ============================================================

  listAudit(options?: AuditQueryOptions): Observable<AuditPage> {
    let params = new HttpParams()
      .set('page', options?.page ?? 0)
      .set('size', options?.size ?? 30);

    if (options?.search?.trim()) {
      params = params.set('search', options.search.trim());
    }
    if (options?.action) {
      params = params.set('action', options.action);
    }
    if (options?.from) {
      params = params.set('from', options.from);
    }
    if (options?.to) {
      params = params.set('to', options.to);
    }

    return this.http.get<AuditPage>(`${this.adminEndpoint}/audit`, { params });
  }

  goToLogin(redirect?: string): void {
    this.router.navigate(['/admin/login'], {
      queryParams: redirect ? { redirect } : undefined,
    });
  }
}
