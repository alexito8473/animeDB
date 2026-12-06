# AnimeDB

Catálogo personal de anime, dibujos y acción real con panel de administración, reproductor de vídeo, subtítulos y gestión de imágenes.

## Stack

- **Frontend:** Angular 22 con SSR, signals y SCSS.
- **Backend:** Spring Boot 4.1, Java 21, Spring Data JPA, Flyway y PostgreSQL 17.
- **Infraestructura:** Docker Compose, FileBrowser para los archivos multimedia y pgAdmin.

## Estructura

```text
animeDB/
├── anime-frontend/          # Aplicación Angular + servidor SSR con proxy /api
├── anime-platform/          # API Spring Boot y migraciones Flyway
├── docker-compose.yml       # PostgreSQL, backend, frontend, pgAdmin y FileBrowser
└── .env.example             # Variables necesarias para Docker
```

## Arranque rápido con Docker

1. Copia las variables de entorno y cambia las claves:

   ```bash
   cp .env.example .env
   ```

2. Levanta los servicios:

   ```bash
   docker compose up -d --build
   ```

3. Abre la aplicación:

   | Servicio | URL |
   |---|---|
   | Frontend | http://localhost:4000 |
   | API | http://localhost:8080 |
   | Swagger UI | http://localhost:8080/swagger-ui.html |
   | pgAdmin | http://localhost:5050 (o `http://$SERVER_LAN_IP:5050`) |
   | FileBrowser | http://localhost:8081 |

Los datos persistentes se guardan en el host:

- `/srv/anime-platform/postgres` — base de datos.
- `/srv/anime-platform/media` — vídeos e imágenes servidos por el backend.
- `/srv/anime-platform/filebrowser` — configuración de FileBrowser.
- `/srv/anime-platform/pgadmin` — configuración de pgAdmin.

En Windows puedes cambiar esas rutas por volúmenes con nombre o por rutas locales en `docker-compose.yml`.

## Desarrollo local

### Backend

Necesita PostgreSQL 17 y las variables `DB_URL`, `DB_USERNAME` y `DB_PASSWORD`.

```bash
cd anime-platform
./mvnw spring-boot:run
```

En Windows:

```powershell
cd anime-platform
.\mvnw.cmd spring-boot:run
```

Flyway aplica `src/main/resources/db/migration/V1__initial_schema_and_demo.sql` al arrancar. La cuenta demo es:

- Correo: `demo@animedb.local`
- Contraseña: `password`

### Frontend

```bash
cd anime-frontend
npm ci
npm start
```

El dev server escucha en http://localhost:4200 y reenvía `/api` a `http://localhost:8080` mediante `proxy.conf.json`.

## Configuración relevante

| Variable | Descripción | Valor por defecto |
|---|---|---|
| `DB_PASSWORD` | Contraseña de PostgreSQL | obligatoria en Docker |
| `DB_URL` | JDBC del backend | `jdbc:postgresql://postgres:5432/anime_db` en Docker |
| `MEDIA_ROOT` | Raíz de vídeos locales | `/srv/anime-platform/media` |
| `VIRTUAL_THREADS` | Hilos virtuales de Java 21 | `true` |
| `DB_POOL_SIZE` | Tamaño máximo del pool Hikari | `10` |
| `PUBLIC_BASE_URL` | URL pública para imágenes y streaming | vacío (relativo) |
| `CORS_ALLOWED_ORIGINS` | Orígenes permitidos | `*` |

## Imágenes de episodios y temporadas

Las imágenes se guardan en `image_asset` como `BYTEA` y pertenecen a un único propietario (`media_id`, `season_id`, `episode_id` o `profile_id`). Desde el panel de administración puedes subir:

- `POSTER`, `BACKDROP`, `GALLERY` y `LOGO` para un medio.
- `POSTER` y `BACKDROP` para una temporada.
- `THUMBNAIL` para un episodio.

La temporada pública muestra la miniatura del episodio automáticamente. Para insertar una imagen por SQL, usa `anime-platform/scripts/episode-thumbnail.sql` como plantilla y genera el archivo con la imagen en base64.

## Seguridad

El panel `/admin` **no tiene autenticación** en esta versión. No lo expongas directamente a Internet sin protegerlo con un proxy inverso, VPN o autenticación adicional.

## Despliegue

El workflow `.github/workflows/deploy.yml` compila frontend y backend en un runner self-hosted y despliega desde `/opt/anime-platform` al hacer push a `master`. Ajusta esa ruta y el runner si usas otro servidor.
