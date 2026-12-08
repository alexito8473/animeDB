import { HttpErrorResponse } from '@angular/common/http';
import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, RouterLink } from '@angular/router';

import { AuthService } from '../../../../services/auth.service';

@Component({
  imports: [FormsModule, RouterLink],
  selector: 'app-admin-reset-password',
  styleUrl: '../auth-shell.scss',
  templateUrl: './admin-reset-password.page.html',
})
export class AdminResetPasswordPage implements OnInit {
  private readonly auth = inject(AuthService);
  private readonly route = inject(ActivatedRoute);

  readonly submitting = signal(false);
  readonly done = signal(false);
  readonly errorMessage = signal('');
  readonly token = signal('');

  form = {
    password: '',
    confirm: '',
  };

  ngOnInit(): void {
    this.auth.ensureCsrf().subscribe();
    this.token.set(this.route.snapshot.queryParamMap.get('token')?.trim() ?? '');
  }

  submit(): void {
    if (this.submitting()) {
      return;
    }
    if (!this.token()) {
      this.errorMessage.set('El enlace no incluye un token válido. Solicita uno nuevo.');
      return;
    }
    if (this.form.password.length < 12) {
      this.errorMessage.set('La contraseña debe tener al menos 12 caracteres.');
      return;
    }
    if (this.form.password !== this.form.confirm) {
      this.errorMessage.set('Las dos contraseñas no coinciden.');
      return;
    }

    this.submitting.set(true);
    this.errorMessage.set('');

    this.auth.resetPassword(this.token(), this.form.password).subscribe({
      next: () => {
        this.submitting.set(false);
        this.done.set(true);
      },
      error: (error: HttpErrorResponse) => {
        this.submitting.set(false);
        this.errorMessage.set(
          (typeof error.error?.message === 'string' && error.error.message) ||
            'No se pudo cambiar la contraseña. Solicita un enlace nuevo.',
        );
      },
    });
  }
}
