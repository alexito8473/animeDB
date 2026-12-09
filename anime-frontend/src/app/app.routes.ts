import { Routes } from '@angular/router';

export const routes: Routes = [
  {
    path: '',
    loadComponent: () => import('./pages/home/home.page').then((m) => m.HomePage),
  },
  {
    path: 'media',
    loadChildren: () => import('./routes/media/media.routes').then((m) => m.MEDIA_ROUTES),
  },
  {
    path: 'search',
    loadChildren: () => import('./routes/search/search.routes').then((m) => m.SEARCH_ROUTES),
  },
  {
    path: 'cuenta',
    loadChildren: () => import('./routes/account/account.routes').then((m) => m.ACCOUNT_ROUTES),
  },
  {
    path: 'admin',
    loadChildren: () => import('./routes/admin/admin.routes').then((m) => m.ADMIN_ROUTES),
  },
  {
    path: '**',
    loadComponent: () => import('./pages/not-found/not-found.page').then((m) => m.NotFoundPage),
  },
];
