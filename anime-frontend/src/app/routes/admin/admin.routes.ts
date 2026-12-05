import { Routes } from '@angular/router';

export const ADMIN_ROUTES: Routes = [
  {
    path: '',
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
    ],
  },
];
