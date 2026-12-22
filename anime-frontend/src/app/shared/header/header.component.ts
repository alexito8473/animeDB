import { isPlatformBrowser } from '@angular/common';
import { afterNextRender, Component, effect, inject, PLATFORM_ID } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import {
  NavigationEnd,
  Router,
  RouterLink,
  RouterLinkActive,
} from '@angular/router';
import { filter, map } from 'rxjs';

import { AccountService } from '../../services/account.service';

@Component({
  imports: [RouterLink, RouterLinkActive],
  selector: 'app-header',
  styleUrl: './header.component.scss',
  templateUrl: './header.component.html',
})
export class HeaderComponent {
  private readonly account = inject(AccountService);
  private readonly router = inject(Router);
  private readonly platformId = inject(PLATFORM_ID);

  readonly session = this.account.session;

  private readonly currentPath = toSignal(
    this.router.events.pipe(
      filter((event): event is NavigationEnd => event instanceof NavigationEnd),
      map((event) => event.urlAfterRedirects.split('?')[0].split('#')[0]),
    ),
    { initialValue: this.router.url.split('?')[0].split('#')[0] },
  );

  constructor() {
    // La cookie de cuenta solo está disponible en el navegador; en SSR se
    // renderiza el estado público y la hidratación actualiza la cabecera.
    afterNextRender(() => {
      this.account.ensureSession().subscribe();
    });

    // Si la cuenta tiene un cambio de contraseña obligatorio, ninguna ruta de
    // usuario es accesible salvo la propia pantalla de cambio. Las rutas de
    // administración mantienen su sesión independiente.
    effect(() => {
      if (!isPlatformBrowser(this.platformId)) {
        return;
      }
      if (!this.account.mustChangePassword()) {
        return;
      }
      const path = this.currentPath();
      if (path === '/cuenta/cambiar-password' || path === '/admin' || path.startsWith('/admin/')) {
        return;
      }
      void this.router.navigate(['/cuenta/cambiar-password']);
    });
  }

  initial(name?: string | null): string {
    const value = name?.trim();
    return value ? value.charAt(0).toUpperCase() : 'U';
  }
}
