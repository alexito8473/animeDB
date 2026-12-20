# AnimeDB · cliente multiplataforma

Cliente Flutter para la API de AnimeDB. Permite explorar el catálogo, consultar
el detalle de series y películas, navegar por temporadas y episodios y
reproducir los vídeos servidos por el backend, tanto en móvil como en escritorio
y Android TV.

No incluye cuentas, favoritos ni sincronización remota: el progreso de
reproducción se guarda únicamente en el dispositivo.

## Funcionalidad

- Inicio con destacados, series y películas.
- Catálogo con búsqueda, filtro por formato, orden y paginación.
- Detalle con sinopsis, géneros, reparto de metadatos, temporadas y episodios.
- Reproductor basado en `media_kit` con controles propios:
  - play/pausa, avance y retroceso de 10 s;
  - barra de progreso con búfer y volumen;
  - selección de fuente, pistas de audio y subtítulos;
  - reanudación desde la última posición guardada;
  - siguiente episodio al finalizar el actual;
  - atajos de teclado y navegación con D-pad en Android TV.
- Ajustes para cambiar la URL del servidor, probar la conexión y borrar el
  progreso local.

## Requisitos

- Flutter 3.50 o superior (Dart 3.14).
- Backend de AnimeDB accesible desde el dispositivo.
- Para escritorio Windows: Visual Studio con las herramientas de C++.
- Para Android: SDK y un dispositivo o emulador; para TV, un dispositivo con
  Android TV o un emulador de TV.

## Configurar la API

La URL base se puede indicar de tres formas:

1. Valor por defecto: `http://localhost:4000`.
2. Al compilar o ejecutar:

   ```bash
   flutter run --dart-define=API_BASE_URL=http://192.168.1.40:4000
   ```

3. En la propia app, desde **Ajustes → Servidor**. El valor se guarda en
   `shared_preferences` y tiene prioridad sobre el valor compilado.

La URL admite `http` y `https` y puede incluir una ruta base. Las rutas relativas
que devuelve el backend (`/api/images/...`, `/api/streaming/...`) se resuelven
contra esa base.

> En un emulador o dispositivo físico, `localhost` apunta al propio dispositivo.
> Usa la IP de la máquina donde corre la API, por ejemplo
> `http://192.168.1.40:4000`.

## Ejecutar

```bash
flutter pub get
flutter run                 # plataforma conectada o de escritorio
flutter run -d windows      # Windows
flutter run -d <device-id>  # Android / Android TV
```

En Android TV el manifiesto declara `LEANBACK_LAUNCHER`, no exige pantalla
táctil y muestra el banner `android/app/src/main/res/drawable/tv_banner.xml`.
La app admite HTTP en texto claro porque el servidor autohospedado suele usar la
red local sin TLS; si publicas la API con HTTPS puedes desactivarlo en
`android/app/src/main/AndroidManifest.xml`.

Para instalar el APK de depuración en un dispositivo o TV:

```bash
flutter build apk --debug
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

El APK universal incluye todas las ABI. Si el tamaño importa, usa
`flutter build apk --release --split-per-abi`.

## Arquitectura

Organización por características con Clean Architecture y BLoC:

```text
lib/
├── app/                 # arranque, router, tema y MaterialApp
├── core/                # configuración, red, almacenamiento y utilidades
├── features/
│   ├── catalog/         # home, catálogo y filtros
│   ├── media_detail/    # detalle, temporadas y episodios
│   ├── player/          # petición de reproducción y pantalla de vídeo
│   └── settings/        # servidor y datos locales
└── shared/              # enums, widgets y scaffolding de navegación
```

Cada feature separa `presentation`, `domain` y `data`. Una única
`AppShellPage` construye la navegación principal y mantiene vivos los BLoCs de
Inicio y Catálogo, de modo que cambiar de pestaña conserva filtros, scroll y
datos ya cargados. Los screens de cada sección viven en `presentation/screen`;
las pages de detalle y reproductor son contenedores de sus rutas y los widgets
reutilizables viven en `presentation/widgets` o `shared/widgets`.

Dependencias principales: `flutter_bloc`, `go_router`, `dio`, `media_kit`,
`shared_preferences` y `cached_network_image`.

## Pruebas y compilación

```bash
flutter analyze
flutter test
flutter build windows --release
flutter build apk --debug
```

Los tests cubren la normalización y persistencia de la URL, el parseo de los
DTOs del catálogo, los casos de uso de reproducción, el `CatalogBloc` y una
prueba de widget de la pantalla de inicio.

## Limitaciones conocidas

- Sin archivos en el volumen de medios del backend, los títulos muestran
  «Sin vídeo disponible» y la reproducción devuelve un error controlado.
- El reproductor usa `media_kit`; la app no está pensada para web.
- No hay inicio de sesión ni sincronización entre dispositivos: el progreso es
  local y se descarta al terminar el vídeo o al borrarlo desde Ajustes.
