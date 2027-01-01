import { HttpErrorResponse } from '@angular/common/http';
import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';

import { QrLoginPanel } from '../../../../components/qr-login-panel/qr-login-panel';
import { QrLoginPollRequest } from '../../../../models/qr-login.model';
import { AuthService } from '../../../../services/auth.service';

@Component({
  imports: [FormsModule, RouterLink, QrLoginPanel],
  selector: 'app-admin-login',
  styleUrl: '../auth-shell.scss',
  templateUrl: './admin-login.page.html',
})
export class AdminLoginPage implements OnInit {
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);
  private readonly route = inject(ActivatedRoute);

  readonly submitting = signal(false);
  readonly errorMessage = signal('');
  readonly qrMode = signal(false);
  readonly bootstrap = this.auth.bootstrapStatus;

  readonly qrStart = (rememberMe: boolean) => this.auth.startQrLogin(rememberMe);
  readonly qrPoll = (ticket: QrLoginPollRequest) => this.auth.pollQrLogin(ticket);

  form = {
    username: '',
    password: '',
    rememberMe: true,
  };

  ngOnInit(): void {
    this.auth.ensureCsrf().subscribe();
    this.auth.loadBootstrapStatus().subscribe({ error: () => undefined });
  }

  submit(): void {
    if (this.submitting() || !this.form.username.trim() || !this.form.password) {
      return;
    }

    this.submitting.set(true);
    this.errorMessage.set('');

    this.auth.login({
      username: this.form.username.trim(),
      password: this.form.password,
      rememberMe: this.form.rememberMe,
    }).subscribe({
      next: (session) => {
        this.submitting.set(false);
        if (session.mustChangePassword) {
          this.router.navigate(['/admin/change-password']);
          return;
        }
        const redirect = this.route.snapshot.queryParamMap.get('redirect');
        const target = redirect?.startsWith('/admin') ? redirect : '/admin';
        this.router.navigateByUrl(target);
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
    this.auth.ensureCsrf().subscribe();
  }

  onQrConfirmed(): void {
    const session = this.auth.session();
    if (!session) {
      this.errorMessage.set(
        'No se pudo completar el acceso con QR. Genera un código nuevo.',
      );
      return;
    }
    if (session.mustChangePassword) {
      this.router.navigate(['/admin/change-password']);
      return;
    }
    const redirect = this.route.snapshot.queryParamMap.get('redirect');
    const target = redirect?.startsWith('/admin') ? redirect : '/admin';
    this.router.navigateByUrl(target);
  }

  onUsePassword(): void {
    this.errorMessage.set('');
    this.qrMode.set(false);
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
    return 'No se pudo iniciar sesión. Revisa tus credenciales.';
  }
}
