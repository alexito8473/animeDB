import { HttpErrorResponse } from '@angular/common/http';
import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';

import { QrLoginPanel } from '../../../components/qr-login-panel/qr-login-panel';
import { QrLoginPollRequest } from '../../../models/qr-login.model';
import { AccountService } from '../../../services/account.service';

@Component({
  imports: [FormsModule, RouterLink, QrLoginPanel],
  selector: 'app-account-login',
  styleUrl: '../auth-shell.scss',
  templateUrl: './account-login.page.html',
})
export class AccountLoginPage implements OnInit {
  private readonly account = inject(AccountService);
  private readonly router = inject(Router);
  private readonly route = inject(ActivatedRoute);

  readonly submitting = signal(false);
  readonly errorMessage = signal('');
  readonly qrMode = signal(false);

  readonly qrStart = (rememberMe: boolean) =>
    this.account.startQrLogin(rememberMe);
  readonly qrPoll = (ticket: QrLoginPollRequest) =>
    this.account.pollQrLogin(ticket);

  form = {
    email: '',
    password: '',
    rememberMe: true,
  };

  ngOnInit(): void {
    this.account.ensureCsrf().subscribe();
  }

  submit(): void {
    if (this.submitting() || !this.form.email.trim() || !this.form.password) {
      return;
    }

    this.submitting.set(true);
    this.errorMessage.set('');

    this.account
      .login({
        email: this.form.email.trim(),
        password: this.form.password,
        rememberMe: this.form.rememberMe,
      })
      .subscribe({
        next: (session) => {
          this.submitting.set(false);
          if (session.mustChangePassword) {
            this.router.navigate(['/cuenta/cambiar-password']);
            return;
          }
          this.router.navigateByUrl(this.redirectTarget());
        },
        error: (error: HttpErrorResponse) => {
          this.submitting.set(false);
          this.errorMessage.set(this.messageFrom(error));
        },
      });
  }

  openQrMode(): void {
    this.errorMessage.set('');
    this.qrMode.set(true);
    this.account.ensureCsrf().subscribe();
  }

  onQrConfirmed(): void {
    const session = this.account.session();
    if (!session) {
      this.errorMessage.set(
        'No se pudo completar el inicio de sesión con QR. Genera un código nuevo.',
      );
      return;
    }
    if (session.mustChangePassword) {
      this.router.navigate(['/cuenta/cambiar-password']);
      return;
    }
    this.router.navigateByUrl(this.redirectTarget());
  }

  onUsePassword(): void {
    this.errorMessage.set('');
    this.qrMode.set(false);
  }

  private redirectTarget(): string {
    const redirect = this.route.snapshot.queryParamMap.get('redirect');
    if (
      redirect &&
      redirect.startsWith('/') &&
      !redirect.startsWith('//') &&
      redirect !== '/cuenta/entrar' &&
      redirect !== '/cuenta/registro'
    ) {
      return redirect;
    }
    return '/cuenta';
  }

  private messageFrom(error: HttpErrorResponse): string {
    const serverMessage = error.error?.message;
    if (typeof serverMessage === 'string' && serverMessage.trim()) {
      return serverMessage;
    }
    if (error.status === 0) {
      return 'No se pudo conectar con el servidor. Comprueba que el backend está en marcha.';
    }
    if (error.status === 429) {
      return 'Demasiados intentos. Espera unos minutos antes de volver a probar.';
    }
    return 'No se pudo iniciar sesión. Revisa el correo y la contraseña.';
  }
}
