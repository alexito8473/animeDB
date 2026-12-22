import { Component, computed, inject } from '@angular/core';
import { Router, RouterLink, RouterLinkActive, RouterOutlet } from '@angular/router';

import { AuthService } from '../../../services/auth.service';

@Component({
  imports: [RouterLink, RouterLinkActive, RouterOutlet],
  selector: 'app-admin-layout',
  styleUrl: './admin-layout.page.scss',
  templateUrl: './admin-layout.page.html',
})
export class AdminLayoutPage {
  private readonly router = inject(Router);
  readonly auth = inject(AuthService);
  readonly session = this.auth.session;

  readonly canReadContent = computed(() => this.auth.hasPermission('CONTENT_READ'));
  readonly canReadStorage = computed(() => this.auth.hasPermission('STORAGE_READ'));
  readonly canManageAdmins = computed(() => this.auth.hasPermission('ADMIN_MANAGE'));
  readonly canManageAccounts = computed(() => this.auth.hasPermission('ACCOUNT_MANAGE'));
  readonly canReadAudit = computed(() => this.auth.hasPermission('AUDIT_READ'));

  logout(): void {
    this.auth.logout().subscribe({
      complete: () => this.router.navigate(['/admin/login']),
      error: () => this.router.navigate(['/admin/login']),
    });
  }
}
