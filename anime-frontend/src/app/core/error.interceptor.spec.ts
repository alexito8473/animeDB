import { HttpErrorResponse, HttpRequest, HttpResponse } from '@angular/common/http';
import { TestBed } from '@angular/core/testing';
import { firstValueFrom, of, throwError } from 'rxjs';

import { AccountService } from '../services/account.service';
import { ToastService } from '../services/toast.service';
import {
  errorInterceptor,
  errorMessageFor,
  extractServerMessage,
  isAccountRequest,
  isLocalError,
} from './error.interceptor';

describe('errorInterceptor helpers', () => {
  it('detecta rutas locales y de cuenta', () => {
    expect(isLocalError('http://localhost:8080/api/account/auth/login')).toBe(true);
    expect(isLocalError('http://localhost:8080/api/auth/login')).toBe(true);
    expect(isLocalError('http://localhost:8080/api/auth/me?x=1')).toBe(true);
    expect(isLocalError('http://localhost:8080/api/auth/qr/start')).toBe(true);
    expect(isLocalError('http://localhost:8080/api/auth/qr/poll')).toBe(true);
    expect(isLocalError('http://localhost:8080/api/account/auth/qr/start')).toBe(true);
    expect(isLocalError('http://localhost:8080/api/account/auth/qr/poll')).toBe(true);
    expect(isLocalError('http://localhost:8080/api/media/foo')).toBe(false);

    expect(isAccountRequest('http://localhost:8080/api/account/summary')).toBe(true);
    expect(isAccountRequest('http://localhost:8080/api/account/media/foo/state')).toBe(true);
    expect(isAccountRequest('http://localhost:8080/api/account/auth/login')).toBe(false);
    expect(isAccountRequest('http://localhost:8080/api/account/auth/qr/start')).toBe(false);
    expect(isAccountRequest('http://localhost:8080/api/account/auth/qr/poll')).toBe(false);
    expect(isAccountRequest('http://localhost:8080/api/admin/accounts')).toBe(false);
  });

  it('extrae el primer error de validación o el mensaje del servidor', () => {
    const withValidation = new HttpErrorResponse({
      status: 400,
      error: {
        message: 'Datos inválidos',
        validationErrors: { title: '  El título es obligatorio  ', other: '' },
      },
    });
    expect(extractServerMessage(withValidation)).toBe('El título es obligatorio');

    const withMessage = new HttpErrorResponse({
      status: 400,
      error: { message: 'Sin permisos' },
    });
    expect(extractServerMessage(withMessage)).toBe('Sin permisos');
    expect(extractServerMessage(new HttpErrorResponse({ status: 400, error: 'texto' }))).toBeNull();
  });

  it('traduce los errores HTTP a mensajes legibles', () => {
    const offline = new HttpErrorResponse({ status: 0 });
    expect(errorMessageFor(offline, '/api/media')).toContain('No se pudo conectar');

    const unauthorized = new HttpErrorResponse({ status: 401 });
    expect(errorMessageFor(unauthorized, '/api/account/summary')).toContain('sesión ha caducado');
    expect(errorMessageFor(unauthorized, '/api/admin/accounts')).toContain('iniciar sesión');

    expect(errorMessageFor(new HttpErrorResponse({ status: 403 }), '/api/admin')).toContain(
      'permisos',
    );
    expect(errorMessageFor(new HttpErrorResponse({ status: 429 }), '/api/media')).toContain(
      'Demasiadas peticiones',
    );
    expect(errorMessageFor(new HttpErrorResponse({ status: 404 }), '/api/media')).toContain(
      'No se encontró',
    );
    expect(errorMessageFor(new HttpErrorResponse({ status: 500 }), '/api/media')).toContain(
      'servidor no está disponible',
    );

    const serverError = new HttpErrorResponse({ status: 400, error: { message: 'Slug repetido' } });
    expect(errorMessageFor(serverError, '/api/admin/media')).toBe('Slug repetido');
  });
});

describe('errorInterceptor', () => {
  const toast = { error: vi.fn() };
  const account = { clearSession: vi.fn() };

  beforeEach(() => {
    toast.error.mockReset();
    account.clearSession.mockReset();
    TestBed.configureTestingModule({
      providers: [
        { provide: ToastService, useValue: toast },
        { provide: AccountService, useValue: account },
      ],
    });
  });

  function run(url: string, error: HttpErrorResponse) {
    const request = new HttpRequest('GET', url);
    const next = vi.fn(() => throwError(() => error));
    return TestBed.runInInjectionContext(() => {
      const result$ = errorInterceptor(request, next);
      return firstValueFrom(result$, { defaultValue: null });
    });
  }

  it('muestra un aviso global y propaga el error', async () => {
    const error = new HttpErrorResponse({ status: 500 });
    await expect(run('http://localhost:8080/api/media', error)).rejects.toBe(error);
    expect(toast.error).toHaveBeenCalledWith(
      'El servidor no está disponible en este momento. Inténtalo de nuevo más tarde.',
    );
    expect(account.clearSession).not.toHaveBeenCalled();
  });

  it('limpia la sesión pública ante un 401 en una ruta privada', async () => {
    const error = new HttpErrorResponse({ status: 401 });
    await expect(run('http://localhost:8080/api/account/summary', error)).rejects.toBe(error);
    expect(account.clearSession).toHaveBeenCalledTimes(1);
    expect(toast.error).toHaveBeenCalledWith('Tu sesión ha caducado. Vuelve a iniciar sesión.');
  });

  it('no duplica avisos de formularios de acceso ni de comprobación de sesión', async () => {
    const loginError = new HttpErrorResponse({ status: 401 });
    await expect(
      run('http://localhost:8080/api/account/auth/login', loginError),
    ).rejects.toBe(loginError);
    expect(account.clearSession).not.toHaveBeenCalled();
    expect(toast.error).not.toHaveBeenCalled();

    const meError = new HttpErrorResponse({ status: 401 });
    await expect(run('http://localhost:8080/api/auth/me', meError)).rejects.toBe(meError);
    expect(account.clearSession).not.toHaveBeenCalled();
    expect(toast.error).not.toHaveBeenCalled();
  });

  it('deja pasar las respuestas correctas sin tocar los avisos', async () => {
    const request = new HttpRequest('GET', 'http://localhost:8080/api/media');
    const response = new HttpResponse({ status: 200, body: [] });
    const next = vi.fn(() => of(response));
    const result = await TestBed.runInInjectionContext(() =>
      firstValueFrom(errorInterceptor(request, next)),
    );
    expect(result).toBe(response);
    expect(toast.error).not.toHaveBeenCalled();
    expect(account.clearSession).not.toHaveBeenCalled();
  });
});
