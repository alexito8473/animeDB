# Contrato Pigeon del reproductor

`native_player.dart` define el contrato tipado entre Flutter y Android:

- `NativePlayerHostApi`: comandos (abrir, play, pausa, seek, pistas, stats...).
- `NativePlayerEventApi`: flujo de eventos (posición, búfer, pistas, errores...).
- `DisplayModeHostApi`: resolución y frecuencia de pantalla del televisor.

## Regenerar

Desde `anime-multi-platform`:

```powershell
dart run pigeon --input pigeons/native_player.dart
```

Se generan:

- `lib/shared/player/data/pigeon/native_player.g.dart`
- `android/app/src/main/kotlin/com/animedb/anime_multi_platform/pigeon/NativePlayer.g.kt`

No edites los archivos `.g.*` a mano: cambia el contrato y vuelve a generar.

## Implementación nativa

- `NativePlayerBridge.kt` implementa `NativePlayerHostApi` y registra el flujo de eventos.
- `NativePlayerController.kt` usa `MediaPlayer` + `SurfaceView` y emite `NativePlayerEvent`.
- `DisplayModeController.kt` implementa `DisplayModeHostApi`.
- `MainActivity.kt` registra todo en `configureFlutterEngine`.

La vista de vídeo sigue siendo una `PlatformView` normal
(`animedb/native_player_view`); Pigeon no genera vistas de plataforma.
