import { DatePipe } from '@angular/common';
import { HttpErrorResponse } from '@angular/common/http';
import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { forkJoin, Observable } from 'rxjs';

import {
  AccountSummary,
  RatedMedia,
  WatchProgress,
} from '../../../models/account.model';
import {
  AccountStatus,
  AdminAccountDetail,
  AdminAccountPasswordResetResponse,
  AdminAccountSummary,
  AdminAccountUpdateRequest,
  AdminProfileUpdateRequest,
} from '../../../models/admin.model';
import { MediaSummary } from '../../../models/media.model';
import { AuthService } from '../../../services/auth.service';

interface ProfileDraft {
  id?: number | null;
  name: string;
  kids: boolean;
  maxAge: number | null;
  language: string;
}

@Component({
  imports: [FormsModule, DatePipe],
  selector: 'app-admin-accounts',
  styleUrl: './admin-accounts.page.scss',
  templateUrl: './admin-accounts.page.html',
})
export class AdminAccountsPage implements OnInit {
  private readonly auth = inject(AuthService);

  readonly accounts = signal<AdminAccountSummary[]>([]);
  readonly totalElements = signal(0);
  readonly totalPages = signal(0);
  readonly page = signal(0);
  readonly pageSize = 20;

  readonly loading = signal(true);
  readonly errorMessage = signal('');
  readonly notice = signal('');
  readonly saving = signal(false);
  readonly busyAccountId = signal<number | null>(null);

  readonly editingId = signal<number | null>(null);
  readonly editing = signal<AdminAccountDetail | null>(null);
  readonly loadingDetail = signal(false);

  readonly activitySummary = signal<AccountSummary | null>(null);
  readonly activityFavorites = signal<MediaSummary[]>([]);
  readonly activityRatings = signal<RatedMedia[]>([]);
  readonly activityHistory = signal<WatchProgress[]>([]);
  readonly activityContinueWatching = signal<WatchProgress[]>([]);
  readonly activityLoading = signal(false);
  readonly activityError = signal('');

  readonly passwordReset = signal<AdminAccountPasswordResetResponse | null>(null);
  readonly copied = signal(false);

  readonly resetDialogAccount = signal<AdminAccountSummary | null>(null);
  readonly resetError = signal('');
  resetForm: {
    mode: 'GENERATED' | 'MANUAL';
    password: string;
    mustChangePassword: boolean;
  } = {
    mode: 'GENERATED',
    password: '',
    mustChangePassword: true,
  };

  search = '';
  statusFilter: '' | AccountStatus = '';

  editForm: {
    email: string;
    accountName: string;
    emailVerified: boolean;
    profiles: ProfileDraft[];
  } = {
    email: '',
    accountName: '',
    emailVerified: false,
    profiles: [],
  };

  readonly maxAges: Array<{ value: number | null; label: string }> = [
    { value: null, label: 'Sin límite' },
    { value: 0, label: 'Todo público' },
    { value: 7, label: '7 años' },
    { value: 13, label: '13 años' },
    { value: 16, label: '16 años' },
    { value: 18, label: '18 años' },
  ];

  ngOnInit(): void {
    this.auth.ensureCsrf().subscribe();
    this.load();
  }

  load(): void {
    this.loading.set(true);
    this.errorMessage.set('');
    this.auth
      .listAccounts({
        search: this.search,
        status: this.statusFilter,
        page: this.page(),
        size: this.pageSize,
      })
      .subscribe({
        next: (result) => {
          this.accounts.set(result.content);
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

  clearFilters(): void {
    this.search = '';
    this.statusFilter = '';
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

  isBusy(account: AdminAccountSummary): boolean {
    return this.busyAccountId() === account.id;
  }

  statusLabel(status: AccountStatus): string {
    switch (status) {
      case 'ACTIVE':
        return 'Activa';
      case 'SUSPENDED':
        return 'Suspendida';
      case 'DELETED':
        return 'Eliminada';
      default:
        return status;
    }
  }

  openEdit(account: AdminAccountSummary): void {
    this.editingId.set(account.id);
    this.editing.set(null);
    this.loadingDetail.set(true);
    this.activitySummary.set(null);
    this.activityFavorites.set([]);
    this.activityRatings.set([]);
    this.activityHistory.set([]);
    this.activityContinueWatching.set([]);
    this.activityLoading.set(true);
    this.activityError.set('');
    this.notice.set('');
    this.errorMessage.set('');
    this.passwordReset.set(null);
    this.copied.set(false);

    this.auth.getAccount(account.id).subscribe({
      next: (detail) => {
        if (this.editingId() !== account.id) {
          return;
        }
        this.editing.set(detail);
        this.editForm = {
          email: detail.email,
          accountName: detail.accountName ?? '',
          emailVerified: detail.emailVerified,
          profiles: detail.profiles.map((profile) => ({
            id: profile.id,
            name: profile.name,
            kids: profile.kids,
            maxAge: profile.maxAge,
            language: profile.language,
          })),
        };
        this.loadingDetail.set(false);
        this.loadActivity(account.id);
      },
      error: (error: HttpErrorResponse) => {
        if (this.editingId() !== account.id) {
          return;
        }
        this.loadingDetail.set(false);
        this.activityLoading.set(false);
        this.editingId.set(null);
        this.errorMessage.set(this.messageFrom(error));
      },
    });
  }

  cancelEdit(): void {
    this.editingId.set(null);
    this.editing.set(null);
    this.loadingDetail.set(false);
    this.activityLoading.set(false);
    this.activityError.set('');
  }

  addProfile(): void {
    this.editForm.profiles = [
      ...this.editForm.profiles,
      { name: '', kids: false, maxAge: null, language: 'es' },
    ];
  }

  removeNewProfile(profile: ProfileDraft): void {
    if (profile.id != null) {
      return;
    }
    this.editForm.profiles = this.editForm.profiles.filter((item) => item !== profile);
  }

  saveEdit(): void {
    if (this.saving()) {
      return;
    }
    const account = this.editing();
    if (!account) {
      return;
    }

    const email = this.editForm.email.trim();
    if (!email || !email.includes('@')) {
      this.notice.set('');
      this.errorMessage.set('Escribe un correo electrónico válido.');
      return;
    }
    if (this.editForm.profiles.length === 0) {
      this.notice.set('');
      this.errorMessage.set('La cuenta debe conservar al menos un perfil.');
      return;
    }

    const names = new Set<string>();
    const profiles: AdminProfileUpdateRequest[] = [];
    for (const draft of this.editForm.profiles) {
      const name = draft.name.trim();
      if (!name) {
        this.notice.set('');
        this.errorMessage.set('El nombre del perfil es obligatorio.');
        return;
      }
      const key = name.toLowerCase();
      if (names.has(key)) {
        this.notice.set('');
        this.errorMessage.set(`Ya existe un perfil con el nombre «${name}».`);
        return;
      }
      names.add(key);
      const language = draft.language.trim();
      if (!language || language.length > 10) {
        this.notice.set('');
        this.errorMessage.set(
          'El idioma del perfil es obligatorio y no puede superar 10 caracteres.',
        );
        return;
      }
      const profile: AdminProfileUpdateRequest = {
        name,
        kids: draft.kids,
        maxAge: draft.maxAge,
        language,
      };
      if (draft.id != null) {
        profile.id = draft.id;
      }
      profiles.push(profile);
    }

    const payload: AdminAccountUpdateRequest = {
      email,
      accountName: this.editForm.accountName.trim(),
      emailVerified: this.editForm.emailVerified,
      profiles,
    };

    this.saving.set(true);
    this.notice.set('');
    this.errorMessage.set('');

    this.auth.updateAccount(account.id, payload).subscribe({
      next: (updated) => {
        this.saving.set(false);
        this.editingId.set(null);
        this.editing.set(null);
        this.notice.set(`Cuenta ${updated.email} actualizada.`);
        this.load();
      },
      error: (error: HttpErrorResponse) => {
        this.saving.set(false);
        this.errorMessage.set(this.messageFrom(error));
      },
    });
  }

  suspend(account: AdminAccountSummary): void {
    if (this.isBusy(account)) {
      return;
    }
    if (
      !confirm(
        `¿Suspender la cuenta ${account.email}? Se cerrarán todas sus sesiones. La cuenta se conserva y puede reactivarse cuando quieras.`,
      )
    ) {
      return;
    }
    this.runAction(
      account,
      this.auth.suspendAccount(account.id),
      `Cuenta ${account.email} suspendida.`,
    );
  }

  reactivate(account: AdminAccountSummary): void {
    if (this.isBusy(account)) {
      return;
    }
    this.runAction(
      account,
      this.auth.reactivateAccount(account.id),
      `Cuenta ${account.email} reactivada.`,
    );
  }

  deleteAccount(account: AdminAccountSummary): void {
    if (this.isBusy(account)) {
      return;
    }
    if (
      !confirm(
        'La cuenta se marcará como eliminada y se cerrarán sus sesiones. El historial se conserva y podrás reactivarla más adelante.',
      )
    ) {
      return;
    }
    this.runAction(
      account,
      this.auth.deleteAccount(account.id),
      `Cuenta ${account.email} eliminada. El historial se conserva.`,
    );
  }

  revokeSessions(account: AdminAccountSummary): void {
    if (this.isBusy(account)) {
      return;
    }
    if (
      !confirm(
        `Se cerrarán todas las sesiones abiertas de ${account.email} en todos los dispositivos.`,
      )
    ) {
      return;
    }
    this.runAction(
      account,
      this.auth.revokeAccountSessions(account.id),
      `Sesiones de ${account.email} revocadas.`,
    );
  }

  togglePasswordChange(account: AdminAccountSummary): void {
    if (this.isBusy(account)) {
      return;
    }
    const mustChange = !account.mustChangePassword;
    this.runAction(
      account,
      this.auth.forceAccountPasswordChange(account.id, mustChange),
      mustChange
        ? `Se exigirá un cambio de contraseña a ${account.email} en su próximo acceso.`
        : `Se ha quitado el cambio obligatorio de contraseña a ${account.email}.`,
    );
  }

  openResetDialog(account: AdminAccountSummary): void {
    if (account.status === 'DELETED') {
      this.notice.set('');
      this.errorMessage.set('Reactiva la cuenta antes de restablecer la contraseña.');
      return;
    }
    this.passwordReset.set(null);
    this.copied.set(false);
    this.notice.set('');
    this.errorMessage.set('');
    this.resetError.set('');
    this.resetForm = {
      mode: 'GENERATED',
      password: '',
      mustChangePassword: true,
    };
    this.resetDialogAccount.set(account);
  }

  cancelResetDialog(): void {
    this.resetDialogAccount.set(null);
    this.resetError.set('');
  }

  submitReset(): void {
    const account = this.resetDialogAccount();
    if (!account || this.isBusy(account)) {
      return;
    }
    const mode = this.resetForm.mode;
    const password = this.resetForm.password;
    if (mode === 'MANUAL') {
      if (!password.trim()) {
        this.resetError.set('Escribe la contraseña nueva.');
        return;
      }
      if (password.length < 12) {
        this.resetError.set('La contraseña nueva debe tener al menos 12 caracteres.');
        return;
      }
    }

    this.resetDialogAccount.set(null);
    this.resetError.set('');
    this.busyAccountId.set(account.id);
    this.notice.set('');
    this.errorMessage.set('');
    this.passwordReset.set(null);
    this.copied.set(false);

    this.auth
      .resetAccountPassword(account.id, {
        mode,
        password: mode === 'MANUAL' ? password : undefined,
        mustChangePassword: this.resetForm.mustChangePassword,
      })
      .subscribe({
        next: (result) => {
          this.busyAccountId.set(null);
          this.passwordReset.set(result);
          this.notice.set(`Contraseña de ${account.email} restablecida.`);
          if (this.editingId() === account.id) {
            this.editing.set(result.account);
          }
          this.load();
        },
        error: (error: HttpErrorResponse) => {
          this.busyAccountId.set(null);
          this.errorMessage.set(this.messageFrom(error));
        },
      });
  }

  async copyPassword(): Promise<void> {
    const password = this.passwordReset()?.password;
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

  dismissPasswordReset(): void {
    this.passwordReset.set(null);
    this.copied.set(false);
  }

  progressText(item: WatchProgress): string {
    const label =
      item.episodeNumber != null
        ? `T${item.seasonNumber}E${item.episodeNumber}${
            item.episodeTitle ? ' · ' + item.episodeTitle : ''
          }`
        : 'Película';
    const state = item.completed ? 'Visto' : `${item.percent}%`;
    return `${item.mediaTitle} · ${label} · ${state}`;
  }

  private runAction(
    account: AdminAccountSummary,
    action: Observable<AdminAccountDetail>,
    successMessage: string,
  ): void {
    if (this.busyAccountId() != null) {
      return;
    }
    this.busyAccountId.set(account.id);
    this.notice.set('');
    this.errorMessage.set('');
    this.passwordReset.set(null);
    this.copied.set(false);

    action.subscribe({
      next: (updated) => {
        this.busyAccountId.set(null);
        this.notice.set(successMessage);
        if (this.editingId() === updated.id) {
          this.editing.set(updated);
        }
        this.load();
      },
      error: (error: HttpErrorResponse) => {
        this.busyAccountId.set(null);
        this.errorMessage.set(this.messageFrom(error));
      },
    });
  }

  private loadActivity(accountId: number): void {
    this.activityLoading.set(true);
    this.activityError.set('');
    forkJoin({
      summary: this.auth.accountSummary(accountId),
      favorites: this.auth.accountFavorites(accountId),
      ratings: this.auth.accountRatings(accountId),
      history: this.auth.accountHistory(accountId),
      continueWatching: this.auth.accountContinueWatching(accountId),
    }).subscribe({
      next: (result) => {
        if (this.editingId() !== accountId) {
          return;
        }
        this.activitySummary.set(result.summary);
        this.activityFavorites.set(result.favorites);
        this.activityRatings.set(result.ratings);
        this.activityHistory.set(result.history);
        this.activityContinueWatching.set(result.continueWatching);
        this.activityLoading.set(false);
      },
      error: (error: HttpErrorResponse) => {
        if (this.editingId() !== accountId) {
          return;
        }
        this.activityLoading.set(false);
        this.activityError.set(this.messageFrom(error));
      },
    });
  }

  private messageFrom(error: HttpErrorResponse): string {
    return (
      (typeof error.error?.message === 'string' && error.error.message) ||
      'No se pudo completar la operación.'
    );
  }
}
