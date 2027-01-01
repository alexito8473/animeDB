import { Routes } from '@angular/router';

import { authGuard, guestGuard, permissionGuard, primaryRegistrationGuard } from '../../core/auth.guards';

export const ADMIN_ROUTES: Routes = [
  {
    path: 'login',
    canActivate: [guestGuard],
    loadComponent: () =>
      import('../../pages/admin/auth/login/admin-login.page').then(
        (m) => m.AdminLoginPage,
      ),
  },
  {
    path: 'register-primary',
    canActivate: [guestGuard, primaryRegistrationGuard],
    loadComponent: () =>
      import('../../pages/admin/auth/register-primary/admin-register-primary.page').then(
        (m) => m.AdminRegisterPrimaryPage,
      ),
  },
  {
    path: 'forgot-password',
    canActivate: [guestGuard],
    loadComponent: () =>
      import('../../pages/admin/auth/forgot-password/admin-forgot-password.page').then(
        (m) => m.AdminForgotPasswordPage,
      ),
  },
  {
    path: 'reset-password',
    loadComponent: () =>
      import('../../pages/admin/auth/reset-password/admin-reset-password.page').then(
        (m) => m.AdminResetPasswordPage,
      ),
  },
  {
    path: '',
    canActivate: [authGuard],
    loadComponent: () =>
      import('../../pages/admin/layout/admin-layout.page').then((m) => m.AdminLayoutPage),
    children: [
      {
        path: '',
        loadComponent: () =>
          import('../../pages/admin/dashboard/admin-dashboard.page').then(
            (m) => m.AdminDashboardPage,
          ),
      },
      {
        path: 'escanear-qr',
        loadComponent: () =>
          import('../../pages/admin/qr-scan/admin-qr-scan.page').then(
            (m) => m.AdminQrScanPage,
          ),
      },
      {
        path: 'media',
        loadComponent: () =>
          import('../../pages/admin/media-list/admin-media-list.page').then(
            (m) => m.AdminMediaListPage,
          ),
      },
      {
        path: 'media/new',
        loadComponent: () =>
          import('../../pages/admin/media-form/admin-media-form.page').then(
            (m) => m.AdminMediaFormPage,
          ),
      },
      {
        path: 'media/:id/edit',
        loadComponent: () =>
          import('../../pages/admin/media-form/admin-media-form.page').then(
            (m) => m.AdminMediaFormPage,
          ),
      },
      {
        path: 'media/:id',
        loadComponent: () =>
          import('../../pages/admin/media-manage/admin-manage.page').then(
            (m) => m.AdminManagePage,
          ),
      },
      {
        path: 'genres',
        loadComponent: () =>
          import('../../pages/admin/genres/admin-genres.page').then(
            (m) => m.AdminGenresPage,
          ),
      },
      {
        path: 'files',
        loadComponent: () =>
          import('../../pages/admin/files/admin-files.page').then(
            (m) => m.AdminFilesPage,
          ),
      },
      {
        path: 'admins',
        canActivate: [permissionGuard],
        data: { permission: 'ADMIN_MANAGE' },
        loadComponent: () =>
          import('../../pages/admin/admins/admin-admins.page').then(
            (m) => m.AdminAdminsPage,
          ),
      },
      {
        path: 'accounts',
        canActivate: [permissionGuard],
        data: { permission: 'ACCOUNT_MANAGE' },
        loadComponent: () =>
          import('../../pages/admin/accounts/admin-accounts.page').then(
            (m) => m.AdminAccountsPage,
          ),
      },
      {
        path: 'audit',
        canActivate: [permissionGuard],
        data: { permission: 'AUDIT_READ' },
        loadComponent: () =>
          import('../../pages/admin/audit/admin-audit.page').then(
            (m) => m.AdminAuditPage,
          ),
      },
      {
        path: 'change-password',
        loadComponent: () =>
          import('../../pages/admin/account/change-password/admin-change-password.page').then(
            (m) => m.AdminChangePasswordPage,
          ),
      },
    ],
  },
];
