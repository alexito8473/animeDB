import { Routes } from '@angular/router';

export const SEARCH_ROUTES: Routes = [
  {
    path: '',
    loadComponent: () => import('../../pages/search/search.page').then((m) => m.SearchPage),
  },
];
