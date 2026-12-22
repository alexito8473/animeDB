import { isPlatformBrowser } from '@angular/common';
import { inject, PLATFORM_ID } from '@angular/core';
import { CanActivateFn, Router } from '@angular/router';
import { map } from 'rxjs';

import { AccountService } from '../services/account.service';

/**
 * Protege el panel del usuario. En SSR no hay cookie disponible, así que se
 * deja renderizar y es el navegador quien redirige si hace falta.
 */
export const accountGuard: CanActivateFn = (_route, state) => {
  if (!isPlatformBrowser(inject(PLATFORM_ID))) {
    return true;
  }

  const account = inject(AccountService);
  const router = inject(Router);

  return account.ensureSession().pipe(
    map((session) => {
      if (!session) {
        return router.createUrlTree(['/cuenta/entrar'], {
          queryParams: { redirect: state.url },
        });
      }
      const path = state.url.split('?')[0];
      if (session.mustChangePassword && path !== '/cuenta/cambiar-password') {
        return router.createUrlTree(['/cuenta/cambiar-password']);
      }
      return true;
    }),
  );
};
