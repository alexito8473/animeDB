import { HttpErrorResponse } from '@angular/common/http';
import { DatePipe } from '@angular/common';
import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';

import {
  AdminRole,
  AdminSession,
  AdminSummary,
  CreateAdminRequest,
  OneTimePasswordResponse,
} from '../../../models/admin.model';
import { AuthService } from '../../../services/auth.service';

@Component({
  imports: [FormsModule, DatePipe],
  selector: 'app-admin-admins',
  styleUrl: './admin-admins.page.scss',
  templateUrl: './admin-admins.page.html',
})
export class AdminAdminsPage implements OnInit {
  private readonly auth = inject(AuthService);

  readonly session = this.auth.session;
  readonly admins = signal<AdminSummary[]>([]);
  readonly roles = signal<AdminRole[]>([]);
  readonly totalElements = signal(0);
  readonly totalPages = signal(0);
  readonly page = signal(0);
  readonly pageSize = 20;

  readonly loading = signal(true);
  readonly errorMessage = signal('');
  readonly notice = signal('');
  readonly oneTime = signal<OneTimePasswordResponse | null>(null);
  readonly copied = signal(false);

  readonly createOpen = signal(false);
  readonly saving = signal(false);
  readonly editingId = signal<number | null>(null);

  search = '';
  roleFilter = '';
  activeFilter: '' | 'true' | 'false' = '';

  createForm = {
    username: '',
    email: '',
    displayName: '',
    roleCode: '',
    mustChangePassword: false,
  };

  editForm = {
    email: '',
    displayName: '',
    roleCode: '',
    mustChangePassword: false,
  };

  ngOnInit(): void {
    this.auth.listRoles().subscribe({
      next: (roles) => {
        this.roles.set(roles);
        if (!this.createForm.roleCode && roles.length > 0) {
          this.createForm.roleCode = roles[roles.length - 1].code;
        }
      },
      error: () => undefined,
    });
    this.load();
  }

  load(): void {
    this.loading.set(true);
    this.errorMessage.set('');
    this.auth
      .listAdmins({
        search: this.search,
        role: this.roleFilter || undefined,
        active:
          this.activeFilter === '' ? undefined : this.activeFilter === 'true',
        page: this.page(),
        size: this.pageSize,
      })
      .subscribe({
        next: (result) => {
          this.admins.set(result.content);
          this.totalElements.set(result.totalElements);
          this.totalPages.set(result.totalPages);
          this.loading.set(false);
        },
        error: (error: HttpErrorResponse) => {
          this.loading.set(false);
          this.errorMessage.set(this.messageFrom(error));
        },
      });
  }

  applyFilters(): void {
    this.page.set(0);
    this.load();
  }

  changePage(delta: number): void {
    const next = this.page() + delta;
    if (next < 0 || next >= this.totalPages()) {
      return;
    }
    this.page.set(next);
    this.load();
  }

  canManage(admin: AdminSummary): boolean {
    const session = this.session();
    if (!session) {
      return false;
    }
    if (admin.id === session.id) {
      return false;
    }
    return admin.roleCode !== 'SUPER_ADMIN' && admin.roleLevel < session.roleLevel;
  }

  isSelf(admin: AdminSummary): boolean {
    return admin.id === this.session()?.id;
  }

  openCreate(): void {
    this.createOpen.set(true);
    this.editingId.set(null);
    this.oneTime.set(null);
    this.notice.set('');
    this.errorMessage.set('');
    const firstRole = this.roles()[this.roles().length - 1];
    this.createForm = {
      username: '',
      email: '',
      displayName: '',
      roleCode: firstRole?.code ?? '',
      mustChangePassword: false,
    };
  }

  cancelCreate(): void {
    this.createOpen.set(false);
  }

  create(): void {
    if (this.saving()) {
      return;
    }
    if (
      !this.createForm.username.trim() ||
      !this.createForm.email.trim() ||
      !this.createForm.roleCode
    ) {
      this.errorMessage.set('Completa el usuario, el correo y el rol.');
      return;
    }

    const payload: CreateAdminRequest = {
      username: this.createForm.username.trim(),
      email: this.createForm.email.trim(),
      displayName: this.createForm.displayName.trim() || undefined,
      roleCode: this.createForm.roleCode,
      mustChangePassword: this.createForm.mustChangePassword,
    };

    this.saving.set(true);
    this.errorMessage.set('');
    this.notice.set('');

    this.auth.createAdmin(payload).subscribe({
      next: (response) => {
        this.saving.set(false);
        this.createOpen.set(false);
        this.oneTime.set(response);
        this.notice.set(`Administrador ${response.admin.username} creado.`);
        this.page.set(0);
        this.load();
      },
      error: (error: HttpErrorResponse) => {
        this.saving.set(false);
        this.errorMessage.set(this.messageFrom(error));
      },
    });
  }

  openEdit(admin: AdminSummary): void {
    this.editingId.set(admin.id);
    this.createOpen.set(false);
    this.oneTime.set(null);
    this.notice.set('');
    this.errorMessage.set('');
    this.editForm = {
      email: admin.email,
      displayName: admin.displayName ?? '',
      roleCode: admin.roleCode,
      mustChangePassword: admin.mustChangePassword,
    };
  }

  cancelEdit(): void {
    this.editingId.set(null);
  }

  saveEdit(admin: AdminSummary): void {
    if (this.saving()) {
      return;
    }

    this.saving.set(true);
    this.errorMessage.set('');
    this.notice.set('');

    const roleChanging = this.editForm.roleCode !== admin.roleCode;
    const mustChangeChanging =
      this.canManage(admin) &&
      this.editForm.mustChangePassword !== admin.mustChangePassword;

    this.auth
      .updateAdmin(admin.id, {
        email: this.editForm.email.trim(),
        displayName: this.editForm.displayName.trim(),
        roleCode: roleChanging ? this.editForm.roleCode : undefined,
        mustChangePassword: mustChangeChanging
          ? this.editForm.mustChangePassword
          : undefined,
      })
      .subscribe({
        next: () => {
          this.saving.set(false);
          this.editingId.set(null);
          this.notice.set(`Administrador ${admin.username} actualizado.`);
          this.load();
        },
        error: (error: HttpErrorResponse) => {
          this.saving.set(false);
          this.errorMessage.set(this.messageFrom(error));
        },
      });
  }

  toggleActive(admin: AdminSummary): void {
    const action = admin.active
      ? this.auth.deactivateAdmin(admin.id)
      : this.auth.activateAdmin(admin.id);

    this.errorMessage.set('');
    this.notice.set('');
    action.subscribe({
      next: () => {
        this.notice.set(
          admin.active
            ? `Administrador ${admin.username} desactivado.`
            : `Administrador ${admin.username} reactivado.`,
        );
        this.load();
      },
      error: (error: HttpErrorResponse) => this.errorMessage.set(this.messageFrom(error)),
    });
  }

  resetPassword(admin: AdminSummary): void {
    this.errorMessage.set('');
    this.notice.set('');
    this.oneTime.set(null);

    this.auth.resetAdminPassword(admin.id, false).subscribe({
      next: (response) => {
        this.oneTime.set(response);
        this.notice.set(`Contraseña de ${admin.username} restablecida.`);
      },
      error: (error: HttpErrorResponse) => this.errorMessage.set(this.messageFrom(error)),
    });
  }

  async copyPassword(): Promise<void> {
    const password = this.oneTime()?.password;
    if (!password) {
      return;
    }
    try {
      await navigator.clipboard.writeText(password);
      this.copied.set(true);
      setTimeout(() => this.copied.set(false), 2500);
    } catch {
      this.copied.set(false);
    }
  }

  dismissOneTime(): void {
    this.oneTime.set(null);
  }

  statusLabel(admin: AdminSummary): string {
    if (admin.lockedUntil) {
      return 'Bloqueado temporalmente';
    }
    return admin.active ? 'Activo' : 'Desactivado';
  }

  private messageFrom(error: HttpErrorResponse): string {
    return (
      (typeof error.error?.message === 'string' && error.error.message) ||
      'No se pudo completar la operación.'
    );
  }
}
