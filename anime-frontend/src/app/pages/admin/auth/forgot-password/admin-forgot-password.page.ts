import { HttpErrorResponse } from '@angular/common/http';
import { Component, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { RouterLink } from '@angular/router';

import { AuthService } from '../../../../services/auth.service';

@Component({
  imports: [FormsModule, RouterLink],
  selector: 'app-admin-forgot-password',
  styleUrl: '../auth-shell.scss',
  templateUrl: './admin-forgot-password.page.html',
})
export class AdminForgotPasswordPage {
  private readonly auth = inject(AuthService);

  readonly submitting = signal(false);
  readonly sent = signal(false);
  readonly errorMessage = signal('');

  email = '';

  submit(): void {
    if (this.submitting() || !this.email.trim()) {
      return;
    }

    this.auth.ensureCsrf().subscribe();
    this.submitting.set(true);
    this.errorMessage.set('');

    this.auth.forgotPassword(this.email.trim()).subscribe({
      next: () => {
        this.submitting.set(false);
        this.sent.set(true);
      },
      error: (error: HttpErrorResponse) => {
        this.submitting.set(false);
        if (error.status === 429) {
          this.errorMessage.set('Demasiadas solicitudes. Espera unos minutos.');
          return;
        }
        this.errorMessage.set(
          (typeof error.error?.message === 'string' && error.error.message) ||
            'No se pudo enviar la solicitud. Inténtalo de nuevo.',
        );
      },
    });
  }
}
