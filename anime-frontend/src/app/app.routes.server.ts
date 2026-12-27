import { RenderMode, ServerRoute } from '@angular/ssr';

export const serverRoutes: ServerRoute[] = [
  {
    // El panel depende de cookies de sesión y CSRF: se renderiza en el cliente.
    path: 'admin/**',
    renderMode: RenderMode.Client,
  },
  {
    // La cuenta pública también depende de la cookie de sesión de usuario.
    path: 'cuenta/**',
    renderMode: RenderMode.Client,
  },
  {
    path: '**',
    renderMode: RenderMode.Server,
  },
];
