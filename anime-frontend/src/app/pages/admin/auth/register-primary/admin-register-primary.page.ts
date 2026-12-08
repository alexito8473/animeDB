import { HttpErrorResponse } from '@angular/common/http';
import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { RouterLink } from '@angular/router';

import { OneTimePasswordResponse } from '../../../../models/admin.model';
import { AuthService } from '../../../../services/auth.service';

@Component({
  imports: [FormsModule, RouterLink],
  selector: 'app-admin-register-primary',
  styleUrl: '../auth-shell.scss',
  templateUrl: './admin-register-primary.page.html',
})
export class AdminRegisterPrimaryPage implements OnInit {
  private readonly auth = inject(AuthService);

  readonly loadingStatus = signal(true);
  readonly submitting = signal(false);
  readonly errorMessage = signal('');
  readonly status = this.auth.bootstrapStatus;
  readonly result = signal<OneTimePasswordResponse | null>(null);
  readonly copied = signal(false);

  form = {
    token: '',
    username: '',
    email: '',
    displayName: '',
  };

  ngOnInit(): void {
    this.auth.ensureCsrf().subscribe();
    this.auth.loadBootstrapStatus().subscribe({
      next: () => this.loadingStatus.set(false),
      error: () => {
        this.loadingStatus.set(false);
        this.errorMessage.set('No se pudo consultar el estado del autorregistro.');
      },
    });
  }

  submit(): void {
    if (this.submitting()) {
      return;
    }
    if (!this.form.token.trim() || !this.form.username.trim() || !this.form.email.trim()) {
      this.errorMessage.set('Completa el token, el usuario y el correo.');
      return;
    }

    this.submitting.set(true);
    this.errorMessage.set('');

    this.auth.registerPrimary({
      token: this.form.token.trim(),
      username: this.form.username.trim(),
      email: this.form.email.trim(),
      displayName: this.form.displayName.trim() || undefined,
    }).subscribe({
      next: (response) => {
        this.submitting.set(false);
        this.result.set(response);
        this.auth.loadBootstrapStatus().subscribe({ error: () => undefined });
      },
      error: (error: HttpErrorResponse) => {
        this.submitting.set(false);
        this.errorMessage.set(this.messageFrom(error));
      },
    });
  }

  async copyPassword(): Promise<void> {
    const password = this.result()?.password;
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

  private messageFrom(error: HttpErrorResponse): string {
    return (
      (typeof error.error?.message === 'string' && error.error.message) ||
      'No se pudo completar el autorregistro.'
    );
  }
}
