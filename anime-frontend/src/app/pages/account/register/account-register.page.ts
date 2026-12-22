import { HttpErrorResponse } from '@angular/common/http';
import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';

import { AccountService } from '../../../services/account.service';

@Component({
  imports: [FormsModule, RouterLink],
  selector: 'app-account-register',
  styleUrl: '../auth-shell.scss',
  templateUrl: './account-register.page.html',
})
export class AccountRegisterPage implements OnInit {
  private readonly account = inject(AccountService);
  private readonly router = inject(Router);
  private readonly route = inject(ActivatedRoute);

  readonly submitting = signal(false);
  readonly errorMessage = signal('');

  form = {
    email: '',
    name: '',
    password: '',
    confirmPassword: '',
    rememberMe: true,
  };

  ngOnInit(): void {
    this.account.ensureCsrf().subscribe();
  }

  submit(): void {
    if (this.submitting()) {
      return;
    }

    const email = this.form.email.trim();
    const password = this.form.password;

    if (!email || !password) {
      this.errorMessage.set('El correo y la contraseña son obligatorios.');
      return;
    }
    if (password.length < 12) {
      this.errorMessage.set('La contraseña debe tener al menos 12 caracteres.');
      return;
    }
    if (password !== this.form.confirmPassword) {
      this.errorMessage.set('Las contraseñas no coinciden.');
      return;
    }

    this.submitting.set(true);
    this.errorMessage.set('');

    this.account
      .registerAccount({
        email,
        name: this.form.name.trim() || undefined,
        password,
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
      return 'Demasiados registros desde esta conexión. Espera unos minutos.';
    }
    if (error.status === 409) {
      return 'Ese correo ya está registrado. Prueba a iniciar sesión.';
    }
    return 'No se pudo crear la cuenta. Revisa los datos e inténtalo de nuevo.';
  }
}
