import { DatePipe } from '@angular/common';
import { HttpErrorResponse } from '@angular/common/http';
import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';

import { AuditLog } from '../../../models/admin.model';
import { AuthService } from '../../../services/auth.service';

@Component({
  imports: [FormsModule, DatePipe],
  selector: 'app-admin-audit',
  styleUrl: './admin-audit.page.scss',
  templateUrl: './admin-audit.page.html',
})
export class AdminAuditPage implements OnInit {
  private readonly auth = inject(AuthService);

  readonly logs = signal<AuditLog[]>([]);
  readonly totalElements = signal(0);
  readonly totalPages = signal(0);
  readonly page = signal(0);
  readonly pageSize = 30;

  readonly loading = signal(true);
  readonly errorMessage = signal('');

  search = '';
  action = '';
  fromDate = '';
  toDate = '';

  readonly actions = [
    'LOGIN_SUCCESS',
    'LOGIN_FAILED',
    'LOGIN_LOCKED',
    'LOGIN_RATE_LIMITED',
    'LOGOUT',
    'PASSWORD_CHANGED',
    'PASSWORD_RESET_REQUESTED',
    'PASSWORD_RESET_RATE_LIMITED',
    'PASSWORD_RESET_COMPLETED',
    'ADMIN_CREATED',
    'ADMIN_UPDATED',
    'ADMIN_ACTIVATED',
    'ADMIN_DEACTIVATED',
    'ADMIN_ROLE_CHANGED',
    'ADMIN_PASSWORD_RESET',
    'SUPER_ADMIN_CREATED',
    'SUPER_ADMIN_RECOVERED',
    'PRIMARY_TOKEN_CREATED',
    'PRIMARY_REGISTERED',
    'PRIMARY_REGISTRATION_REJECTED',
    'ACCOUNT_UPDATED',
    'ACCOUNT_SUSPENDED',
    'ACCOUNT_REACTIVATED',
    'ACCOUNT_DELETED',
    'ACCOUNT_PASSWORD_RESET',
    'ACCOUNT_FORCE_PASSWORD_CHANGE',
    'ACCOUNT_SESSIONS_REVOKED',
  ];

  ngOnInit(): void {
    this.load();
  }

  load(): void {
    this.loading.set(true);
    this.errorMessage.set('');

    this.auth
      .listAudit({
        search: this.search,
        action: this.action || undefined,
        from: this.toIso(this.fromDate, false),
        to: this.toIso(this.toDate, true),
        page: this.page(),
        size: this.pageSize,
      })
      .subscribe({
        next: (result) => {
          this.logs.set(result.content);
          this.totalElements.set(result.totalElements);
          this.totalPages.set(result.totalPages);
          this.loading.set(false);
        },
        error: (error: HttpErrorResponse) => {
          this.loading.set(false);
          this.errorMessage.set(
            (typeof error.error?.message === 'string' && error.error.message) ||
              'No se pudo cargar la auditoría.',
          );
        },
      });
  }

  applyFilters(): void {
    this.page.set(0);
    this.load();
  }

  clearFilters(): void {
    this.search = '';
    this.action = '';
    this.fromDate = '';
    this.toDate = '';
    this.applyFilters();
  }

  changePage(delta: number): void {
    const next = this.page() + delta;
    if (next < 0 || next >= this.totalPages()) {
      return;
    }
    this.page.set(next);
    this.load();
  }

  actionLabel(action: string): string {
    const labels: Record<string, string> = {
      LOGIN_SUCCESS: 'Inicio de sesión',
      LOGIN_FAILED: 'Intento fallido',
      LOGIN_LOCKED: 'Cuenta bloqueada',
      LOGIN_RATE_LIMITED: 'Límite de acceso',
      LOGOUT: 'Cierre de sesión',
      PASSWORD_CHANGED: 'Contraseña cambiada',
      PASSWORD_RESET_REQUESTED: 'Reset solicitado',
      PASSWORD_RESET_RATE_LIMITED: 'Límite de reset',
      PASSWORD_RESET_COMPLETED: 'Reset completado',
      ADMIN_CREATED: 'Administrador creado',
      ADMIN_UPDATED: 'Administrador editado',
      ADMIN_ACTIVATED: 'Administrador activado',
      ADMIN_DEACTIVATED: 'Administrador desactivado',
      ADMIN_ROLE_CHANGED: 'Rol cambiado',
      ADMIN_PASSWORD_RESET: 'Contraseña restablecida',
      SUPER_ADMIN_CREATED: 'Superadministrador creado',
      SUPER_ADMIN_RECOVERED: 'Superadministrador recuperado',
      PRIMARY_TOKEN_CREATED: 'Token del principal creado',
      PRIMARY_REGISTERED: 'Administrador principal registrado',
      PRIMARY_REGISTRATION_REJECTED: 'Autorregistro rechazado',
      ACCOUNT_UPDATED: 'Cuenta de usuario editada',
      ACCOUNT_SUSPENDED: 'Cuenta de usuario suspendida',
      ACCOUNT_REACTIVATED: 'Cuenta de usuario reactivada',
      ACCOUNT_DELETED: 'Cuenta de usuario eliminada',
      ACCOUNT_PASSWORD_RESET: 'Contraseña de usuario restablecida',
      ACCOUNT_FORCE_PASSWORD_CHANGE: 'Cambio obligatorio de contraseña',
      ACCOUNT_SESSIONS_REVOKED: 'Sesiones de usuario revocadas',
    };
    return labels[action] ?? action;
  }

  private toIso(date: string, endOfDay: boolean): string | undefined {
    if (!date) {
      return undefined;
    }
    const suffix = endOfDay ? 'T23:59:59' : 'T00:00:00';
    const parsed = new Date(`${date}${suffix}`);
    return Number.isNaN(parsed.getTime()) ? undefined : parsed.toISOString();
  }
}
