# AnimeDB

Catálogo personal de anime, dibujos y acción real con panel de administración, reproductor de vídeo, subtítulos y gestión de imágenes.

El catálogo público sigue abierto. La autenticación solo protege el panel `/admin` y la API de administración. Cualquier visitante puede crear una cuenta independiente en `/cuenta/registro` para guardar favoritos, valoraciones, progreso de visionado, historial y recomendaciones.

## Stack

- **Frontend:** Angular 22 con SSR, signals y SCSS.
- **Gateway:** Caddy como único punto de entrada; `/api` va directo al backend y el resto al SSR.
- **Backend:** Spring Boot 4.1, Java 21, Spring Security, Spring Data JPA, Flyway y PostgreSQL 17.
- **Sesiones y rendimiento:** Redis para sesiones de administrador, caché del catálogo, versión global del catálogo y límites de acceso.
- **Correo:** Mailpit en local; SMTP configurable para Gmail dedicado en producción.
- **Infraestructura:** Docker Compose, Caddy, FileBrowser para los archivos multimedia y pgAdmin.

## Estructura

```text
animeDB/
├── anime-frontend/          # Angular SSR (solo HTML y estáticos)
├── anime-platform/          # API Spring Boot y migraciones Flyway
├── Caddyfile                # Gateway: /api al backend, resto al frontend
├── docker-compose.yml       # PostgreSQL, Redis, Mailpit, backend, frontend, Caddy, pgAdmin y FileBrowser
└── .env.example             # Variables necesarias para Docker
```

## Arranque rápido con Docker

1. Copia las variables de entorno y cambia todas las claves:

   ```bash
   cp .env.example .env
   ```

2. Prepara las carpetas persistentes. El backend se ejecuta como UID 1000 y necesita escribir en `.confg` y en `media`:

   ```bash
   sudo install -d -m 700 -o 1000 -g 1000 /srv/anime-platform/.confg
   sudo install -d -m 755 -o 1000 -g 1000 /srv/anime-platform/media
   ```

   El servicio `config-init` vuelve a ajustar los permisos de `.confg` al arrancar.

3. Levanta los servicios:

   ```bash
   docker compose up -d --build
   ```

4. Abre la aplicación:

   | Servicio | URL |
   |---|---|
   | AnimeDB (gateway Caddy) | http://localhost:4000 |
   | Cuenta de usuario | http://localhost:4000/cuenta |
   | Panel de administración | http://localhost:4000/admin |
   | API (solo localhost) | http://localhost:8080 |
   | Swagger UI | http://localhost:8080/swagger-ui.html |
   | Mailpit (correo de desarrollo) | http://localhost:8025 |
   | pgAdmin | http://localhost:5050 (o `http://$SERVER_LAN_IP:5050`) |
   | FileBrowser | http://localhost:8081 |

   PostgreSQL, Redis, la API y FileBrowser están publicados solo en `127.0.0.1`. El puerto `4000` lo ocupa Caddy: `/api` se envía directamente al backend y el resto al frontend Angular. Node no transporta vídeo ni imágenes.

Los datos persistentes se guardan en el host:

- `/srv/anime-platform/postgres` — base de datos.
- `/srv/anime-platform/redis` — sesiones, caché y límites.
- `/srv/anime-platform/media` — vídeos e imágenes. Con `MEDIA_DIRECT_DELIVERY=true`, Caddy sirve los vídeos directamente y Spring solo redirige.
- `/srv/anime-platform/.confg` — credenciales de recuperación del superadministrador y token temporal del administrador principal.
- `/srv/anime-platform/caddy` — configuración y estado de Caddy.
- `/srv/anime-platform/filebrowser` — configuración de FileBrowser.
- `/srv/anime-platform/pgadmin` — configuración de pgAdmin.

En Windows puedes cambiar esas rutas por volúmenes con nombre o por rutas locales en `docker-compose.yml`.

## Primer arranque y administradores

Al arrancar sin administradores, el backend crea un `SUPER_ADMIN` llamado `admin` con una contraseña aleatoria. Las credenciales quedan en:

```text
/srv/anime-platform/.confg/bootstrap-admin.json
```

El archivo se guarda en texto plano con permisos `600` y la carpeta con `700`, fuera de Git y de la web pública. Si el superadministrador cambia su contraseña o su correo, el archivo se actualiza. Su cuenta `admin@animedb.local` no recibe correos: la recuperación del superadministrador es ese archivo.

El archivo también contiene el token de un solo uso para autorregistrar al `ADMIN_PRIMARY` en:

```text
http://localhost:4000/admin/register-primary
```

El primary elige su usuario y correo; el programa genera su contraseña y la muestra una sola vez. El token se elimina del archivo después de usarse y el backend no vuelve a generarlo en los siguientes arranques. La página de autorregistro deja de estar disponible y el frontend oculta el enlace; si alguien escribe la URL a mano, se le redirige al login. Solo puede existir un `ADMIN_PRIMARY` activo: si se desactiva o se elimina lógicamente, el superadministrador puede crear el reemplazo desde el panel.

### Sesiones de administrador

La casilla **Mantener sesión iniciada** viene marcada por defecto. Con ella, la cookie `ANIMEDB_SESSION` es persistente y la sesión sobrevive al cierre del navegador; se renueva con el uso y caduca tras 30 días de inactividad (`REMEMBER_ME_TIMEOUT`). Si se desmarca, la cookie se borra al cerrar el navegador y la sesión caduca a las 8 horas (`SESSION_TIMEOUT`).

La cookie es `HttpOnly`, `SameSite=Lax` y `Secure` cuando `SESSION_COOKIE_SECURE=true`. No se guarda ningún token de sesión en `localStorage`. El logout, el cambio de contraseña, el reset y la desactivación de la cuenta invalidan las sesiones.

### Roles

| Rol | Nivel | Puede |
|---|---:|---|
| `SUPER_ADMIN` | 100 | Todo. Solo uno, no se puede borrar ni crear otro. No puede desactivarse. |
| `ADMIN_PRIMARY` | 80 | Todo el contenido, el almacenamiento, los administradores y la auditoría. Solo uno activo. |
| `ADMIN` | 60 | Contenido y almacenamiento; no gestiona administradores. |
| `EDITOR` | 40 | Crear y editar contenido; no borra. |
| `WRITER` | 30 | Crear contenido. |
| `DELETER` | 20 | Borrar contenido. |
| `READER` | 10 | Solo lectura. |

Los administradores no se borran: se desactivan para conservar la auditoría. Nadie puede autodesactivarse ni quitarse el rol. Las contraseñas generadas son permanentes por defecto; el creador puede marcar «debe cambiar contraseña» y el usuario siempre puede cambiarla voluntariamente.

### Recuperación de contraseña

- Caduca a los 10 minutos y es de un solo uso.
- Máximo 10 solicitudes al día por cuenta y 20 por IP.
- Espera mínima de 60 segundos entre solicitudes.
- El token se guarda hasheado en la base de datos; el enlace se genera en el worker de correo.
- La respuesta del formulario es genérica exista o no la cuenta.
- Al completar el cambio se invalidan las sesiones anteriores.

Los correos se encolan en `email_outbox` y se envían con reintentos. En local puedes verlos en Mailpit.

### Auditoría

`SUPER_ADMIN` y `ADMIN_PRIMARY` pueden consultar en `/admin/audit` los inicios y cierres de sesión, intentos fallidos, bloqueos, cambios de contraseña, resets, altas y cambios de administradores y límites alcanzados. Nunca se guardan contraseñas ni tokens en claro.

## Cuentas de usuario públicas

Las cuentas de usuario son independientes de los administradores: otra tabla, otra cookie y otra sesión. Un usuario público nunca recibe permisos del panel ni comparte `SecurityContext` con un administrador.

- Registro en `/cuenta/registro`, acceso en `/cuenta/entrar` y panel en `/cuenta`.
- Puede marcar títulos como favoritos, puntuarlos de 1 a 5, puntuar episodios y marcar como vistos un anime, una temporada o un episodio.
- El reproductor guarda cada pocos segundos el minuto en el que se quedó y ofrece reanudar desde el panel o desde `?episode=...&t=...`.
- El panel muestra estadísticas, continuar viendo, historial, favoritos, valoraciones y recomendaciones basadas en los géneros de los títulos que le gustan.

La sesión usa la cookie `ANIMEDB_ACCOUNT_SESSION`, `HttpOnly` y `SameSite=Lax`, con un token opaco guardado en Redis (`animedb:account:session:*`) y respaldo en memoria si Redis está desactivado. Con «Mantener sesión iniciada» dura 30 días (`ACCOUNT_REMEMBER_ME_TIMEOUT`); sin marcar, 8 horas (`ACCOUNT_SESSION_TIMEOUT`). El catálogo y la API `/api/account/**` son públicos para lectura; cada operación de biblioteca exige la cuenta en el propio servicio.

## Desarrollo local

### Backend

Necesita PostgreSQL 17, Redis y las variables `DB_URL`, `DB_USERNAME`, `DB_PASSWORD`, `REDIS_HOST` y `REDIS_PASSWORD`.

```bash
cd anime-platform
./mvnw spring-boot:run
```

En Windows:

```powershell
cd anime-platform
.\mvnw.cmd spring-boot:run
```

Flyway aplica las migraciones de `src/main/resources/db/migration` al arrancar. El superadministrador se crea en `anime-platform/.confg/bootstrap-admin.json`.

Para arrancar sin Redis en un entorno de desarrollo aislado:

```bash
REDIS_ENABLED=false CACHE_TYPE=none ./mvnw spring-boot:run
```

### Frontend

```bash
cd anime-frontend
npm ci
npm start
```

El dev server escucha en http://localhost:4200 y reenvía `/api` a `http://localhost:8080` mediante `proxy.conf.json`.

### Pruebas

```bash
cd anime-platform
./mvnw test

cd ../anime-frontend
npm run build
```

## Configuración relevante

| Variable | Descripción | Valor por defecto |
|---|---|---|
| `DB_PASSWORD` | Contraseña de PostgreSQL | obligatoria en Docker |
| `DB_URL` | JDBC del backend | `jdbc:postgresql://postgres:5432/anime_db` en Docker |
| `REDIS_PASSWORD` | Contraseña de Redis | obligatoria en Docker |
| `REDIS_ENABLED` | Activa sesiones, caché y límites en Redis | `true` |
| `CACHE_TYPE` | Tipo de caché de Spring | `redis` |
| `SESSION_TIMEOUT` | Duración de la sesión sin recordar | `8h` |
| `REMEMBER_ME_TIMEOUT` | Duración de la sesión con «Mantener sesión iniciada» | `30d` |
| `SESSION_COOKIE_SECURE` | Cookie solo por HTTPS | `false` |
| `MEDIA_ROOT` | Raíz de vídeos locales | `/srv/anime-platform/media` |
| `MEDIA_DIRECT_DELIVERY` | Caddy sirve `/media` y Spring responde `302` | `false`; `true` en Docker |
| `MEDIA_PUBLIC_PREFIX` | Prefijo público de los vídeos | `/media` |
| `VIRTUAL_THREADS` | Hilos virtuales de Java 21 | `true` |
| `DB_POOL_SIZE` | Tamaño máximo del pool Hikari | `30` |
| `LOCAL_CACHE_MAX_SIZE` | Entradas de la caché L1 Caffeine | `10000` |
| `LOCAL_CACHE_TTL` | Vida de la caché L1 | `2m` |
| `CACHE_TTL` | Vida de la caché L2 Redis | `5m` |
| `ACCOUNT_SESSION_TIMEOUT` | Sesión pública sin recordar | `8h` |
| `ACCOUNT_REMEMBER_ME_TIMEOUT` | Sesión pública con «Mantener sesión iniciada» | `30d` |
| `HTTP_PORT` | Puerto público del gateway Caddy | `4000` |
| `APP_PUBLIC_URL` | URL final usada en los enlaces de correo | `http://localhost:4000` |
| `PUBLIC_BASE_URL` | URL pública para imágenes y streaming | vacío (relativo) |
| `CORS_ALLOWED_ORIGINS` | Orígenes permitidos para llamar a la API | `*` |
| `TRUST_PROXY` | Confía en `X-Forwarded-For` del gateway | `true` en Docker |
| `ADMIN_CONFIG_DIR` | Carpeta de `.confg` | `.confg` |
| `MAIL_HOST` / `MAIL_PORT` | Servidor SMTP | `localhost:1025` |
| `MAIL_ENABLED` | Envía correos reales | `false` |

## Imágenes de episodios y temporadas

Las imágenes se guardan en `image_asset` como `BYTEA` y pertenecen a un único propietario (`media_id`, `season_id`, `episode_id` o `profile_id`). Desde el panel de administración puedes subir:

- `POSTER`, `BACKDROP`, `GALLERY` y `LOGO` para un medio.
- `POSTER` y `BACKDROP` para una temporada.
- `THUMBNAIL` para un episodio.

La temporada pública muestra la miniatura del episodio automáticamente. Las URLs de imagen incluyen una versión (`?v=...`) basada en `updated_at`, de modo que el navegador puede cachearlas de forma agresiva sin servir una imagen vieja. También se devuelve `ETag` y se responde `304 Not Modified` cuando corresponde.

Para insertar una imagen por SQL, usa `anime-platform/scripts/episode-thumbnail.sql` como plantilla y genera el archivo con la imagen en base64.

## Streaming, conexiones y capacidad

El vídeo se sirve con peticiones HTTP `Range`. Cada vez que se mueve la barra de progreso, el navegador cancela la petición anterior y abre otra para el nuevo fragmento.

Antes, todo `/api` pasaba por Node SSR. Si Node no cerraba la petición ascendente al cancelar el navegador, cada salto dejaba un socket leyendo el archivo. Las 682 conexiones y los ~668 MB de buffers podían ser **una sola sesión moviendo la barra**, no 682 espectadores.

Ahora:

- Caddy recibe `/api/*` y habla directamente con Spring Boot.
- Node solo renderiza HTML y sirve los archivos estáticos.
- Caddy reutiliza conexiones y propaga la cancelación del navegador al backend.
- El proxy de Node queda como respaldo para desarrollo y destruye el socket ascendente en cuanto se cancela la petición.

### Entrega directa de vídeo

Con `MEDIA_DIRECT_DELIVERY=true` (valor por defecto en Docker), Spring ya no mueve los bytes del vídeo:

1. La petición de reproducción entra por `/api`.
2. Spring valida el título y responde `302` hacia `/media/...`.
3. Caddy sirve el archivo desde `/srv/anime-platform/media` con `file_server`, `sendfile`, soporte de `Range` (`206 Partial Content`) y caché de larga duración para los segmentos.

El contenedor del gateway monta `/srv/anime-platform/media` en `/srv/media:ro`; el backend sigue montándolo para las subidas del panel. En desarrollo local sin Caddy, deja `MEDIA_DIRECT_DELIVERY=false` para que Spring entregue el vídeo con `Range`.

`scripts/optimize-media.sh` reduce el bitrate de los archivos con `ffmpeg` sin tocar los originales. Por defecto solo muestra el plan; con `APPLY=1` escribe la versión optimizada.

### Caché, PostgreSQL y logs

- **Caché L1 Caffeine:** hasta 10.000 entradas durante 2 minutos delante de Redis, que sigue siendo la caché L2 compartida (5 minutos). La versión global del catálogo invalida ambas capas al cambiar contenido.
- **PostgreSQL:** Hikari usa 30 conexiones por defecto, con timeouts de 5 segundos y `keepalive`; el pool anterior de 100 podía agotar `max_connections`.
- **Logs Docker:** cada servicio rota `json-file` a 10 MB por archivo y conserva 3, para no llenar el disco.
- **PostgreSQL en Docker:** `shm_size: 256mb` evita fallos por la memoria compartida por defecto.

Comprobación rápida de la entrega directa, con un episodio real:

```bash
curl -I http://localhost:4000/api/media/stream/ID
# 302 Location: /media/...
curl -I -H "Range: bytes=0-1023" http://localhost:4000/media/RUTA
# 206 Partial Content
```

### ¿Cuántos usuarios aguanta?

No lo limita el número de conexiones TCP, sino el ancho de banda de subida y la lectura de disco. Como referencia:

```text
espectadores ≈ (Mbps de subida × 0,8) / Mbps por vídeo
```

| Subida | 3 Mbps | 5 Mbps | 8 Mbps |
|---|---:|---:|---:|
| 100 Mbps | ~26 | ~16 | ~10 |
| 300 Mbps | ~80 | ~48 | ~30 |
| 600 Mbps | ~160 | ~96 | ~60 |
| 1 Gbps | ~266 | ~160 | ~100 |

Para 1.000 espectadores a 5 Mbps hacen falta unos 5 Gbps (≈625 MB/s) de salida sostenida y un disco capaz de ese ritmo. No es viable desde una conexión doméstica: a esa escala hay que usar CDN o almacenamiento de objetos (Cloudflare R2/Stream, Bunny, S3 + CloudFront) o un servidor dedicado con nginx y `sendfile`.

Para comprobarlo en casa:

- `docker stats` para ver RAM y CPU de `anime-frontend`, `anime-backend` y `anime-gateway`.
- Mueve la barra de progreso 50 veces y comprueba que las conexiones al backend vuelven al nivel inicial (`ss -tan | grep :8080` en el host, o `/proc/net/tcp` dentro del contenedor).
- `docker compose logs -f gateway` para detectar errores o cancelaciones.

## Acceso remoto y aplicaciones

El backend no debe publicarse directamente en Internet. El punto de entrada es Caddy, que envía `/api` al backend sin pasar por Node y puede exponerse mediante:

- **Tailscale** para acceso privado desde los dispositivos del propietario.
- **Cloudflare Tunnel + Access** si se quiere acceso público con autenticación adicional.

En ambos casos, ajusta `APP_PUBLIC_URL`, `CORS_ALLOWED_ORIGINS`, `HTTP_PORT` y pon `SESSION_COOKIE_SECURE=true` cuando uses HTTPS. La futura app Flutter para Android TV, móvil, iOS, Windows y macOS consumirá la misma API; iOS requerirá un Mac y una cuenta de Apple para compilar y firmar.

## Despliegue

El workflow `.github/workflows/deploy.yml` compila frontend y backend en un runner self-hosted y despliega desde `/opt/anime-platform` al hacer push a `master`. El runner debe estar encendido y con Docker activo; si aparece en estado `queued`, GitHub está esperando al runner. El despliegue recrea `backend`, `frontend` y `gateway`, valida el compose y comprueba que Caddy sirve tanto `/api` como la web en el puerto 4000. Ajusta esa ruta y el runner si usas otro servidor.
