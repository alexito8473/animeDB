import { isPlatformBrowser } from '@angular/common';
import { inject, PLATFORM_ID } from '@angular/core';
import { CanActivateFn, Router } from '@angular/router';
import { map } from 'rxjs';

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
