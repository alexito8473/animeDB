import { Routes } from '@angular/router';

import { accountGuard } from '../../core/account.guard';

export const ACCOUNT_ROUTES: Routes = [
  {
    path: '',
    canActivate: [accountGuard],
    loadComponent: () =>
      import('../../pages/account/dashboard/account-dashboard.page').then(
        (m) => m.AccountDashboardPage,
      ),
  },
  {
    path: 'cambiar-password',
    canActivate: [accountGuard],
    loadComponent: () =>
      import('../../pages/account/change-password/account-change-password.page').then(
        (m) => m.AccountChangePasswordPage,
      ),
  },
  {
    path: 'entrar',
    loadComponent: () =>
      import('../../pages/account/login/account-login.page').then((m) => m.AccountLoginPage),
  },
  {
    path: 'registro',
    loadComponent: () =>
      import('../../pages/account/register/account-register.page').then(
        (m) => m.AccountRegisterPage,
      ),
  },
];
