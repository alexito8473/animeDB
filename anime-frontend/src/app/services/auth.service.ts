import { HttpClient, HttpParams } from '@angular/common/http';
import { computed, inject, Injectable, signal } from '@angular/core';
import { Router } from '@angular/router';
import { catchError, Observable, of, shareReplay, tap } from 'rxjs';

import {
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

  /**
   * Recupera la cookie CSRF y el estado de la sesión. Es idempotente y se puede
   * llamar desde cualquier página pública de autenticación.
   */
  ensureCsrf(): Observable<unknown> {
    if (!this.csrfRequest$) {
      this.csrfRequest$ = this.http.get(`${this.endpoint}/csrf`).pipe(
        catchError(() => of(null)),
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
