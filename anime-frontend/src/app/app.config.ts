import {
  ApplicationConfig,
  provideBrowserGlobalErrorListeners,
} from '@angular/core';
import {
  provideRouter,
  withInMemoryScrolling,
} from '@angular/router';
import {
  provideClientHydration,
  withEventReplay,
  withHttpTransferCacheOptions,
} from '@angular/platform-browser';
import {
  provideHttpClient,
  withFetch,
  withInterceptors,
  withXsrfConfiguration,
} from '@angular/common/http';
import { routes } from './app.routes';
import { credentialsInterceptor } from './core/credentials.interceptor';
import { errorInterceptor } from './core/error.interceptor';

/**
 * Solo se transfieren respuestas públicas de catálogo renderizadas en SSR.
 * Las rutas privadas de cuenta, administración y autenticación nunca viajan
 * en el HTML hidratado.
 */
export function isTransferableForHydration(url: string): boolean {
  const path = url.split('?')[0];
  return !/\/(account|admin|auth)(\/|$)/.test(path);
}

export const appConfig: ApplicationConfig = {
  providers: [
    provideBrowserGlobalErrorListeners(),
    provideHttpClient(
      withFetch(),
      withInterceptors([credentialsInterceptor, errorInterceptor]),
      withXsrfConfiguration({
        cookieName: 'XSRF-TOKEN',
        headerName: 'X-XSRF-TOKEN',
      }),
    ),
    provideRouter(
      routes,
      withInMemoryScrolling({
        scrollPositionRestoration: 'enabled',
        anchorScrolling: 'enabled',
      }),
    ),
    provideClientHydration(
      withEventReplay(),
      withHttpTransferCacheOptions({
        filter: (request) =>
          request.method === 'GET' && isTransferableForHydration(request.url),
      }),
    ),
  ],
};
