import { HttpErrorResponse } from '@angular/common/http';
import { Component, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router } from '@angular/router';

import { AuthService } from '../../../../services/auth.service';

@Component({
  imports: [FormsModule],
  selector: 'app-admin-change-password',
  styleUrl: './admin-change-password.page.scss',
  templateUrl: './admin-change-password.page.html',
})
export class AdminChangePasswordPage {
  private readonly router = inject(Router);

  readonly auth = inject(AuthService);

  readonly session = this.auth.session;
  readonly submitting = signal(false);
  readonly message = signal('');
  readonly errorMessage = signal('');

  form = {
    currentPassword: '',
    newPassword: '',
    confirm: '',
  };

  submit(): void {
    if (this.submitting()) {
      return;
    }
    if (this.form.newPassword.length < 12) {
      this.errorMessage.set('La contraseña nueva debe tener al menos 12 caracteres.');
      return;
    }
    if (this.form.newPassword !== this.form.confirm) {
      this.errorMessage.set('Las dos contraseñas nuevas no coinciden.');
      return;
    }

    this.submitting.set(true);
    this.errorMessage.set('');
    this.message.set('');

    const wasForced = this.auth.mustChangePassword();

    this.auth
      .changePassword(this.form.currentPassword, this.form.newPassword)
      .subscribe({
        next: () => {
          this.submitting.set(false);
          this.form = { currentPassword: '', newPassword: '', confirm: '' };
          if (wasForced) {
            this.router.navigate(['/admin']);
            return;
          }
          this.message.set('Contraseña actualizada. Las demás sesiones se han cerrado.');
        },
        error: (error: HttpErrorResponse) => {
          this.submitting.set(false);
          this.errorMessage.set(
            (typeof error.error?.message === 'string' && error.error.message) ||
              'No se pudo cambiar la contraseña.',
          );
        },
      });
  }
}
