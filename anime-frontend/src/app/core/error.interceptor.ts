import { HttpErrorResponse, HttpInterceptorFn } from '@angular/common/http';
import { inject } from '@angular/core';
import { catchError, throwError } from 'rxjs';

import { AccountService } from '../services/account.service';
import { ToastService } from '../services/toast.service';

/**
 * Rutas cuyos errores ya se muestran de forma local en formularios de acceso
 * o en la carga inicial de sesión; no deben duplicar un toast global.
 */
const LOCAL_ERROR_PATTERNS = [
  /\/auth\/me$/,
  /\/auth\/csrf$/,
  /\/auth\/bootstrap-status$/,
  /\/auth\/(login|logout|register|forgot-password|reset-password|change-password)$/,
  /\/auth\/qr\/[^/?]+$/,
  /\/account\/auth\/.+$/,
];

function normalizePath(url: string): string {
  return url.split('?')[0].split('#')[0];
}

export function isLocalError(url: string): boolean {
  const path = normalizePath(url);
  return LOCAL_ERROR_PATTERNS.some((pattern) => pattern.test(path));
}

export function isAccountRequest(url: string): boolean {
  const path = normalizePath(url);
  return /\/account\//.test(path) && !/\/account\/auth(\/|$)/.test(path);
}

export function extractServerMessage(error: HttpErrorResponse): string | null {
  const body: unknown = error.error;
  if (!body || typeof body !== 'object') {
    return null;
  }

  const payload = body as { message?: unknown; validationErrors?: unknown };
  const validation = payload.validationErrors;
  if (validation && typeof validation === 'object') {
    const first = Object.values(validation as Record<string, unknown>).find(
      (value): value is string => typeof value === 'string' && value.trim().length > 0,
    );
    if (first) {
      return first.trim();
    }
  }

  if (typeof payload.message === 'string' && payload.message.trim()) {
    return payload.message.trim();
  }
  return null;
}

export function errorMessageFor(error: HttpErrorResponse, url: string): string {
  if (error.status === 0) {
    return 'No se pudo conectar con el servidor. Comprueba tu conexión e inténtalo de nuevo.';
  }

  const serverMessage = extractServerMessage(error);

  if (error.status === 401) {
    if (isAccountRequest(url)) {
      return 'Tu sesión ha caducado. Vuelve a iniciar sesión.';
    }
    return serverMessage ?? 'Necesitas iniciar sesión para continuar.';
  }

  if (error.status === 403) {
    return serverMessage ?? 'No tienes permisos para realizar esta acción.';
  }

  if (error.status === 429) {
    return serverMessage ?? 'Demasiadas peticiones. Espera un momento e inténtalo de nuevo.';
  }

  if (serverMessage) {
    return serverMessage;
  }

  if (error.status === 404) {
    return 'No se encontró el recurso solicitado.';
  }
  if (error.status >= 500) {
    return 'El servidor no está disponible en este momento. Inténtalo de nuevo más tarde.';
  }
  return 'No se pudo completar la petición.';
}

/**
 * Traduce errores HTTP a avisos legibles, limpia la sesión pública cuando el
 * backend responde 401 en una ruta privada y evita avisos duplicados en los
 * formularios de acceso.
 */
export const errorInterceptor: HttpInterceptorFn = (request, next) => {
  const toast = inject(ToastService);
  const account = inject(AccountService);

  return next(request).pipe(
    catchError((error: unknown) => {
      if (error instanceof HttpErrorResponse) {
        if (error.status === 401 && isAccountRequest(request.url)) {
          account.clearSession();
        }
        if (!isLocalError(request.url)) {
          toast.error(errorMessageFor(error, request.url));
        }
      }
      return throwError(() => error);
    }),
  );
};
