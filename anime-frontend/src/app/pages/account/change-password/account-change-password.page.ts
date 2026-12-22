import { HttpErrorResponse } from '@angular/common/http';
import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router, RouterLink } from '@angular/router';

import { AccountService } from '../../../services/account.service';

@Component({
  imports: [FormsModule, RouterLink],
  selector: 'app-account-change-password',
  styleUrls: ['../auth-shell.scss', './account-change-password.page.scss'],
  templateUrl: './account-change-password.page.html',
})
export class AccountChangePasswordPage implements OnInit {
  private readonly account = inject(AccountService);
  private readonly router = inject(Router);

  readonly session = this.account.session;
  readonly forced = this.account.mustChangePassword;
  readonly submitting = signal(false);
  readonly message = signal('');
  readonly errorMessage = signal('');

  form = {
    currentPassword: '',
    newPassword: '',
    confirm: '',
  };

  ngOnInit(): void {
    this.account.ensureCsrf().subscribe();
  }

  submit(): void {
    if (this.submitting()) {
      return;
    }
    if (!this.form.currentPassword) {
      this.message.set('');
      this.errorMessage.set('Escribe tu contraseña actual.');
      return;
    }
    if (this.form.newPassword.length < 12) {
      this.message.set('');
      this.errorMessage.set('La contraseña nueva debe tener al menos 12 caracteres.');
      return;
    }
    if (this.form.newPassword !== this.form.confirm) {
      this.message.set('');
      this.errorMessage.set('Las dos contraseñas nuevas no coinciden.');
      return;
    }

    this.submitting.set(true);
    this.message.set('');
    this.errorMessage.set('');
    const wasForced = this.forced();

    this.account
      .changePassword(this.form.currentPassword, this.form.newPassword)
      .subscribe({
        next: () => {
          this.submitting.set(false);
          this.form = { currentPassword: '', newPassword: '', confirm: '' };
          if (wasForced) {
            this.router.navigate(['/cuenta']);
            return;
          }
          this.message.set('Contraseña actualizada. Las demás sesiones se han cerrado.');
        },
        error: (error: HttpErrorResponse) => {
          this.submitting.set(false);
          this.errorMessage.set(this.messageFrom(error));
        },
      });
  }

  logout(): void {
    this.account.logout().subscribe(() => this.router.navigate(['/']));
  }

  initial(): string {
    const name = this.session()?.name?.trim();
    return name ? name.charAt(0).toUpperCase() : 'U';
  }

  private messageFrom(error: HttpErrorResponse): string {
    const serverMessage = error.error?.message;
    if (typeof serverMessage === 'string' && serverMessage.trim()) {
      return serverMessage;
    }
    if (error.status === 0) {
      return 'No se pudo conectar con el servidor. Comprueba que el backend está en marcha.';
    }
    return 'No se pudo cambiar la contraseña.';
  }
}
