# AnimeDB · cliente multiplataforma (Flutter)

Cliente Flutter de AnimeDB para móvil, escritorio, Android TV y web. Permite
explorar el catálogo, ver detalles de series y películas, reproducir vídeos con
`media_kit`, gestionar la cuenta pública (favoritos, progreso, valoraciones y
recomendaciones) y administrar todo el catálogo desde el panel de
administración.

## Funcionalidad

- **Inicio** con cartelera de destacados, filas de series y películas, búsqueda
  y actualización manual.
- **Catálogo** con búsqueda, filtro por categoría y formato, orden y paginación.
- **Detalle** con sinopsis, géneros, metadatos, reparto de capítulos,
  temporadas y episodios.
- **Reproductor** basado en `media_kit` con controles propios:
  - play/pausa, avance y retroceso de 10 s;
  - barra de progreso con búfer y volumen;
  - selección de fuente, pistas de audio y subtítulos;
  - reanudación desde la última posición guardada;
  - siguiente episodio al finalizar el actual;
  - atajos de teclado y navegación con D-pad en Android TV.
- **Cuenta pública**: registro, inicio y cierre de sesión, cambio de contraseña,
  recuperación de contraseña, favoritos, vistos, valoraciones, historial,
  “seguir viendo” y recomendaciones. La sesión viaja en una cookie `HttpOnly`
  (`ANIMEDB_ACCOUNT_SESSION`) y se reenvía con CSRF en móvil/escritorio.
- **Panel de administración**: acceso de administradores, registro inicial del
  administrador primario, gestión de medios, temporadas, episodios, vídeos,
  imágenes, géneros, cuentas públicas, administradores, auditoría y
  almacenamiento. La sesión usa la cookie `ANIMEDB_SESSION`.
- **Ajustes**: URL del servidor con prueba de conexión, tema claro/oscuro,
  modo de entrada (táctil/ratón o mando), preferencias del reproductor y
  borrado del progreso local.
- **Persistencia local**: el progreso de reproducción se guarda en el
  dispositivo y se sincroniza con la cuenta cuando hay sesión iniciada. Las
  cookies de sesión se guardan en `SharedPreferences` (fuera de web, donde las
  gestiona el navegador) respetando `Path`, `Domain`, `Secure`, `Max-Age` y
  caducidad.

## Requisitos

- Flutter 3.50 o superior (Dart 3.14).
- Backend de AnimeDB accesible desde el dispositivo.
- Para escritorio Windows: Visual Studio con las herramientas de C++.
- Para Android: SDK y un dispositivo o emulador; para TV, un dispositivo con
  Android TV o un emulador de TV.

## Configurar la API

La URL base se puede indicar de tres formas, por orden de prioridad:

1. En la propia app, desde **Ajustes → Servidor**. El valor se guarda en
   `shared_preferences` y tiene prioridad sobre el valor compilado.
2. Al compilar o ejecutar:
   ```bash
   flutter run --dart-define=API_BASE_URL=http://192.168.1.40:4000
   ```
3. Valor por defecto: `http://localhost:4000`.

La URL admite `http` y `https` y puede incluir una ruta base. Las rutas relativas
que devuelve el backend (`/api/images/...`, `/api/streaming/...`) se resuelven
contra esa base.

> En un emulador o dispositivo físico, `localhost` apunta al propio dispositivo.
> Para el emulador Android usa `http://10.0.2.2:4000` o la IP de la máquina donde
> corre la API, por ejemplo `http://192.168.1.40:4000`.

La app admite HTTP en texto claro porque el servidor autohospedado suele usar la
red local sin TLS; si publicas la API con HTTPS puedes desactivar
`usesCleartextTraffic` en `android/app/src/main/AndroidManifest.xml`.

## Ejecutar

```bash
flutter pub get
flutter run                 # plataforma conectada o de escritorio
flutter run -d windows      # Windows
flutter run -d <device-id>  # Android / Android TV
```

En Android TV el manifiesto declara `LEANBACK_LAUNCHER`, no exige pantalla
táctil y muestra el banner `android/app/src/main/res/drawable/tv_banner.xml`.

Para instalar el APK de depuración en un dispositivo o TV:

```bash
flutter build apk --debug
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

El APK universal incluye todas las ABI. Si el tamaño importa, usa
`flutter build apk --release --split-per-abi`.

## Arquitectura

Organización por capas y características, con `flutter_bloc`, `provider`,
`go_router` y `dio`:

```text
lib/
├── main.dart                # composición de dependencias y arranque
├── app/
│   ├── account/             # AccountController (sesión pública)
│   ├── admin/               # AdminController (sesión de administración)
│   ├── router/              # rutas y guardas de navegación
│   ├── theme/               # paleta AnimeDB (estilo streaming) y tema
│   └── ...                  # entrada, scroll behavior
├── core/
│   ├── config/              # AppConfig (URL del servidor)
│   ├── network/             # ApiClient (cookies, CSRF, 401), ApiException
│   ├── storage/             # progreso local de reproducción
│   └── utils/
├── shared/
│   ├── domain/              # enums de dominio
│   ├── player/              # motores de reproducción, controles y mini player
│   └── widgets/             # estado, foco, imágenes, cabeceras de sección
└── ui/
    ├── data/                # datasources, modelos y repositorios
    ├── domain/              # entidades y casos de uso
    └── presentation/
        ├── bloc/            # HomeBloc, CatalogBloc, MediaDetailBloc, PlayerBloc
        ├── page/            # contenedores de rutas
        ├── screen/          # inicio, catálogo, detalle, cuenta, admin, ajustes
        └── widgets/         # tarjetas, carrusel, filas, auth, episodios
```

`ApiClient` resuelve la URL base en cada petición (cambiar el servidor en
Ajustes surte efecto sin recrear repositorios), añade el token CSRF en las
peticiones mutantes, reintenta una vez si el token caduca (403) y notifica de
sesiones caducadas (401) para que los controladores limpien el estado local.
`PersistentCookieStore` implementa el matching de cookies (`Path`, `Domain`,
`Secure`, expiración y borrado con `Max-Age=0`) sin depender de plugins nativos.

## Pruebas y análisis

```bash
flutter analyze
flutter test
flutter build windows --release
flutter build apk --debug
```

Las pruebas cubren:

- configuración y normalización de la URL del servidor;
- `ApiClient` (parámetros, CSRF implícito, 401) y `PersistentCookieStore`;
- parseo de DTOs del catálogo y de la cuenta;
- repositorios de cuenta y administración (con un cliente HTTP falso);
- `AccountController`, `AdminController`, `CatalogBloc` y casos de uso de
  reproducción;
- widgets clave (inicio, teclado en pantalla, campo remoto, reproductor) y
  pantallas de la cuenta/admin.

## Limitaciones conocidas

- Sin archivos en el volumen de medios del backend, los títulos muestran
  «Sin vídeo disponible» y la reproducción devuelve un error controlado.
- La app está pensada para móvil, escritorio, Android TV y web; el reproductor
  nativo con `media_kit` ofrece su mejor experiencia en las plataformas de
  escritorio y móvil.
- El almacenamiento de cookies usa `SharedPreferences` (no cifrado). Si el
  dispositivo es compartido, cierra sesión al terminar.
