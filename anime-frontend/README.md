# AnimeDB · Frontend Angular

Interfaz web pública y panel de administración de AnimeDB. Está construida con Angular 22, SSR (renderizado en servidor), signals, SCSS y un diseño propio inspirado en las plataformas de streaming modernas.

El catálogo público se renderiza en servidor para buscadores (`/`, `/media`, `/media/:slug`, `/media/:slug/seasons/:seasonNumber`, `/search`), mientras que `/cuenta/**` y `/admin/**` se renderizan en el cliente porque dependen de cookies de sesión y CSRF.

## Requisitos

- Node.js 22 o superior y npm.
- El backend Spring Boot (`anime-platform`) en marcha, por defecto en `http://localhost:8080`. En desarrollo el frontend proxya `/api` hacia esa dirección.

## Desarrollo

```bash
npm install
npm start
```

La aplicación queda en `http://localhost:4000`.

Para trabajar con SSR y el proxy de `/api` integrados en Express:

```bash
npm run build
npm run serve:ssr:anime-frontend
```

## Comandos

| Comando | Descripción |
|---|---|
| `npm start` | Servidor de desarrollo de Angular con proxy hacia la API. |
| `npm run build` | Build de producción con SSR en `dist/anime-frontend`. |
| `npm run serve:ssr:anime-frontend` | Arranca el servidor Node/Express de producción. |
| `npm test -- --watch=false` | Ejecuta las pruebas unitarias (Vitest + jsdom). |
| `npx ng lint` | No configurado en este proyecto; usa `npx tsc -p tsconfig.app.json --noEmit` para comprobar tipos. |

## Variables de entorno del servidor

El servidor Express (`src/server.ts`) se encarga de servir los estáticos, proxear `/api`, generar `robots.txt` y `sitemap.xml`, y delegar el resto en Angular SSR.

| Variable | Por defecto | Uso |
|---|---|---|
| `PORT` | `4000` | Puerto del servidor Node. |
| `API_PROXY_TARGET` | `http://localhost:8080` | Backend al que se reenvían las peticiones `/api`. |
| `API_PROXY_MAX_SOCKETS` | `64` | Conexiones simultáneas máximas hacia la API. |
| `TRUST_PROXY` | `false` | Activa `trust proxy` si hay un proxy de confianza delante. |
| `SSR_API_BASE_URL` | `http://127.0.0.1:8080/api` | URL absoluta usada por Angular durante el SSR. |

En navegador la API se resuelve con `window.__ANIMEDB_CONFIG__.apiBaseUrl` si existe; si no, usa `/api` (same-origin a través de Caddy o del proxy de desarrollo).

## Funcionalidades

- **Catálogo público:** portada con destacados, listado filtrable y paginado, búsqueda, ficha de título y página de temporada con reproductor de episodios.
- **Reproductor:** progreso guardado y reanudado para películas y episodios, cambio de fuentes y subtítulos. El elemento `<video>` usa `preload="none"` y se libera explícitamente (`pause()`, retirada de `src` y `load()`) al cambiar de fuente, de episodio o al salir de la página.
- **Cuenta de usuario:** registro, acceso, recuperación y cambio de contraseña, favoritos, valoraciones, historial, progreso y recomendaciones. La sesión vive en cookies `HttpOnly`; el frontend mantiene solo el estado de la interfaz.
- **Panel de administración:** gestión de medios, temporadas, episodios, imágenes, fuentes de vídeo, almacenamiento, cuentas, administradores y auditoría.
- **Errores y avisos:** interceptor global que traduce errores HTTP, limpia la sesión ante un `401` en rutas privadas y muestra avisos no duplicados mediante `ToastService`.
- **SEO:** metadatos por página (título, descripción, Open Graph, Twitter, canonical, robots y JSON-LD) con `SeoService`; `robots.txt` y `sitemap.xml` dinámicos.

## Rendimiento

- Hidratación con `withFetch()`, `withEventReplay()` y caché de transferencia HTTP para respuestas públicas, excluyendo `/account`, `/admin` y `/auth`.
- Carga diferida por rutas (`loadComponent`/`loadChildren`) y componentes con `ChangeDetectionStrategy.OnPush`.
- Imágenes con dimensiones intrínsecas, `loading="lazy"` y `decoding="async"` cuando corresponde.
- Cancelación de peticiones reactivas con `switchMap` y `takeUntilDestroyed` al navegar o buscar.
- Proxy Express que destruye la petición ascendente cuando el navegador cancela una descarga de vídeo o una petición Range.

## Estructura

```text
src/
├── app/
│   ├── app.config.ts          # Providers de aplicación, hidratación y HTTP
│   ├── app.routes.ts          # Rutas principales (público, cuenta, admin)
│   ├── app.routes.server.ts   # Modos de renderizado SSR/cliente
│   ├── core/                  # Interceptores (credenciales, errores)
│   ├── models/                # Interfaces de dominio y DTOs
│   ├── services/              # Acceso a API, sesión, SEO, avisos
│   ├── components/            # Cabecera, pie, tarjetas, hero, toasts...
│   ├── routes/                # Rutas hijas lazy (media, search, account, admin)
│   └── pages/                 # Páginas públicas, de cuenta y de administración
├── server.ts                  # Express: estáticos, proxy, robots y sitemap
├── main.ts                    # Arranque del cliente
└── styles.scss                # Variables de diseño y estilos compartidos
```

## Pruebas

Las pruebas usan el builder `@angular/build:unit-test` con Vitest:

```bash
npm test -- --watch=false
```

Los tests cubren, entre otros, la aplicación, `ToastService`, el interceptor de errores, `SeoService`, la ficha de película y la temporada (cambio de fuente, cambio de episodio y liberación del vídeo al salir).
