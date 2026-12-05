import { Routes } from '@angular/router';

export const MEDIA_ROUTES: Routes = [
  {
    path: '',
    loadComponent: () => import('../../pages/media/list/list.page').then((m) => m.ListPage),
  },
  {
    path: ':slug/seasons/:seasonNumber',
    loadComponent: () => import('../../pages/media/season/season.page').then((m) => m.SeasonPage),
  },
  {
    path: ':slug',
    loadComponent: () => import('../../pages/media/detail/detail.page').then((m) => m.DetailPage),
  },
];
