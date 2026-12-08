import { isPlatformBrowser } from '@angular/common';
import { inject, PLATFORM_ID } from '@angular/core';
import { CanActivateFn, Router } from '@angular/router';
import { catchError, map, of } from 'rxjs';

import { AuthService } from '../services/auth.service';

const isBrowser = () => isPlatformBrowser(inject(PLATFORM_ID));

export const authGuard: CanActivateFn = (_route, state) => {
  if (!isBrowser()) {
    return true;
  }

  const auth = inject(AuthService);
  const router = inject(Router);

  return auth.ensureSession().pipe(
    map((session) => {
      if (!session) {
        return router.createUrlTree(['/admin/login'], {
          queryParams: { redirect: state.url },
        });
      }
      if (session.mustChangePassword && !state.url.startsWith('/admin/change-password')) {
        return router.createUrlTree(['/admin/change-password']);
      }
      return true;
    }),
  );
};

export const guestGuard: CanActivateFn = () => {
  if (!isBrowser()) {
    return true;
  }

  const auth = inject(AuthService);
  const router = inject(Router);

  return auth
    .ensureSession()
    .pipe(map((session) => (session ? router.createUrlTree(['/admin']) : true)));
};

/**
 * El autorregistro del ADMIN_PRIMARY solo está disponible mientras el backend
 * lo indique. Cuando ya existe un administrador principal (o fue creado desde
 * el panel), la página desaparece de la navegación y esta guarda impide
 * abrirla escribiendo la URL a mano.
 */
export const primaryRegistrationGuard: CanActivateFn = () => {
  if (!isBrowser()) {
    return true;
  }

  const auth = inject(AuthService);
  const router = inject(Router);

  return auth.loadBootstrapStatus().pipe(
    map((status) =>
      status.primaryRegistrationOpen
        ? true
        : router.createUrlTree(['/admin/login']),
    ),
    catchError(() => of(router.createUrlTree(['/admin/login']))),
  );
};

export const permissionGuard: CanActivateFn = (route) => {
  if (!isBrowser()) {
    return true;
  }

  const auth = inject(AuthService);
  const router = inject(Router);
  const permission = route.data?.['permission'] as string | undefined;

  return auth.ensureSession().pipe(
    map((session) => {
      if (!session) {
        return router.createUrlTree(['/admin/login']);
      }
      if (permission && !auth.hasPermission(permission)) {
        return router.createUrlTree(['/admin']);
      }
      return true;
    }),
  );
};
