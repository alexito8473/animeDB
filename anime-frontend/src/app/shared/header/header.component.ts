import { afterNextRender, Component, inject } from '@angular/core';
import { RouterLink, RouterLinkActive } from '@angular/router';

import { AccountService } from '../../services/account.service';

@Component({
  imports: [RouterLink, RouterLinkActive],
  selector: 'app-header',
  styleUrl: './header.component.scss',
  templateUrl: './header.component.html',
})
export class HeaderComponent {
  private readonly account = inject(AccountService);

  readonly session = this.account.session;

  constructor() {
    // La cookie de cuenta solo está disponible en el navegador; en SSR se
    // renderiza el estado público y la hidratación actualiza la cabecera.
    afterNextRender(() => {
      this.account.ensureSession().subscribe();
    });
  }

  initial(name?: string | null): string {
    const value = name?.trim();
    return value ? value.charAt(0).toUpperCase() : 'U';
  }
}
