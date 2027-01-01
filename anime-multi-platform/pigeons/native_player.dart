import 'package:pigeon/pigeon.dart';

/// Contrato Pigeon del reproductor nativo de Android y del cambio de modo de
/// pantalla.
///
/// Se genera con:
///
/// ```
/// dart run pigeon --input pigeons/native_player.dart
/// ```
///
/// El resultado está en `lib/shared/player/data/pigeon/native_player.g.dart`
/// y en `android/app/src/main/kotlin/com/animedb/anime_multi_platform/pigeon/
/// NativePlayer.g.kt`.
@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/shared/player/data/pigeon/native_player.g.dart',
    dartPackageName: 'anime_multi_platform',
    kotlinOut: 'android/app/src/main/kotlin/com/animedb/anime_multi_platform/pigeon/NativePlayer.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'com.animedb.anime_multi_platform.pigeon',
    ),
  ),
)
/// Motor de vídeo nativo de Android.
enum NativePlayerEngineType { exoPlayer, mediaPlayer }

/// Superficie sobre la que el reproductor nativo dibuja el vídeo.
///
/// - `nativeSurface`: un `SurfaceView` Android real integrado con composición
///   híbrida. Evita pasar cada fotograma por la textura y el compositor de
///   Flutter, por lo que reduce la carga de GPU/CPU en televisores.
/// - `flutterTexture`: una textura de Flutter (`TextureRegistry`), útil como
///   alternativa si la vista nativa da problemas en un dispositivo concreto.
enum NativeVideoOutput { flutterTexture, nativeSurface }

class NativePlayerOpenRequest {
  NativePlayerOpenRequest({
    required this.url,
    required this.startAtMs,
    required this.autoPlay,
    required this.matchDisplayMode,
    required this.prefer1080p,
    required this.engine,
    required this.bufferSeconds,
    required this.output,
    this.decoderName,
  });

  String url;
  int startAtMs;
  bool autoPlay;
  bool matchDisplayMode;
  bool prefer1080p;
  NativePlayerEngineType engine;

  /// Segundos de búfer de red (solo ExoPlayer; MediaPlayer lo ignora).
  int bufferSeconds;

  /// Superficie de salida del vídeo.
  NativeVideoOutput output;

  /// Nombre exacto del decodificador de vídeo que debe preferir ExoPlayer.
  ///
  /// `null` o vacío significa selección automática. MediaPlayer no permite
  /// forzar el decodificador y lo ignora.
  String? decoderName;
}

/// Decodificador de vídeo expuesto por MediaCodec.
class NativeVideoDecoderInfo {
  NativeVideoDecoderInfo({
    required this.name,
    required this.hardwareAccelerated,
    required this.softwareOnly,
    required this.alias,
    required this.supportedTypes,
    required this.failedBefore,
  });

  String name;
  bool hardwareAccelerated;
  bool softwareOnly;
  bool alias;

  /// Tipos MIME de vídeo que puede decodificar (por ejemplo video/avc).
  List<String> supportedTypes;

  /// El reproductor ya detectó que este decodificador no entrega imagen o
  /// falla al inicializarse en este dispositivo. «Automático» lo evita.
  bool failedBefore;
}

class NativePlayerTrack {
  NativePlayerTrack({
    required this.id,
    required this.label,
    required this.selected,
    this.language,
  });

  String id;
  String label;
  String? language;
  bool selected;
}

class NativePlayerTracks {
  NativePlayerTracks({
    required this.audio,
    required this.subtitle,
    this.selectedAudioTrackId,
    this.selectedSubtitleTrackId,
  });

  List<NativePlayerTrack> audio;
  List<NativePlayerTrack> subtitle;
  String? selectedAudioTrackId;
  String? selectedSubtitleTrackId;
}

enum NativePlayerEventType {
  prepared,
  position,
  buffering,
  playing,
  completed,
  videoSize,
  tracks,
  contentFps,
  error,
  info,
}

/// Evento del reproductor nativo.
///
/// Se usa una sola clase con campos opcionales para que el flujo tipado
/// transporte todos los cambios sin crear diez subclases.
class NativePlayerEvent {
  NativePlayerEvent({
    required this.type,
    this.durationMs,
    this.positionMs,
    this.bufferedMs,
    this.playing,
    this.buffering,
    this.completed,
    this.width,
    this.height,
    this.contentFps,
    this.tracks,
    this.message,
    this.extra,
  });

  NativePlayerEventType type;
  int? durationMs;
  int? positionMs;
  int? bufferedMs;
  bool? playing;
  bool? buffering;
  bool? completed;
  int? width;
  int? height;
  double? contentFps;
  NativePlayerTracks? tracks;
  String? message;
  int? extra;
}

class NativePlayerStats {
  NativePlayerStats({
    required this.width,
    required this.height,
    required this.bufferedPercent,
    required this.decoder,
    required this.renderer,
    this.contentFps,
    this.displayFps,
    this.codec,
    this.droppedFrames,
    this.decodedFrames,
    this.bufferSeconds,
    this.bandwidthKbps,
    this.requestedEngine,
    this.activeEngine,
  });

  int width;
  int height;
  double? contentFps;
  double? displayFps;
  String? codec;
  String decoder;
  String renderer;
  int? droppedFrames;
  int? decodedFrames;
  double bufferedPercent;

  /// Segundos de vídeo ya cargados por delante de la posición actual.
  double? bufferSeconds;

  /// Estimación del ancho de banda de red en kbps.
  double? bandwidthKbps;

  /// Motor solicitado por Ajustes (por ejemplo MediaPlayer).
  String? requestedEngine;

  /// Motor que está reproduciendo realmente (por ejemplo ExoPlayer).
  String? activeEngine;
}

class NativeDisplayMode {
  NativeDisplayMode({
    required this.id,
    required this.width,
    required this.height,
    required this.refreshRate,
  });

  int id;
  int width;
  int height;
  double refreshRate;
}

@HostApi()
abstract class NativePlayerHostApi {
  void open(NativePlayerOpenRequest request);

  void play();

  void pause();

  void seekTo(int positionMs);

  void setVolume(double volume);

  void setRate(double rate);

  void selectAudioTrack(String id);

  void selectSubtitleTrack(String? id);

  NativePlayerStats getStats();

  /// Decodificadores de vídeo que el firmware expone a MediaCodec.
  List<NativeVideoDecoderInfo> listVideoDecoders();

  /// Olvida los decodificadores marcados como problemáticos en este dispositivo.
  void clearFailedVideoDecoders();

  /// Crea una textura de Flutter para dibujar el vídeo sin PlatformView.
  ///
  /// Devuelve el id de textura o -1 si el motor de Flutter no lo soporta.
  int createVideoTexture();

  void releaseVideoTexture();

  void release();
}

/// Flujo de eventos del reproductor (posición, búfer, pistas, errores...).
///
/// En Kotlin se registra con `StreamPlayerEventsStreamHandler`; en Dart se
/// consume con la función generada `streamPlayerEvents()`.
@EventChannelApi()
abstract class NativePlayerEventApi {
  NativePlayerEvent streamPlayerEvents();
}

@HostApi()
abstract class DisplayModeHostApi {
  List<NativeDisplayMode> supportedModes();

  bool setMode(int id);

  void restoreMode();
}
