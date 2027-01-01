import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../models/display_mode.dart';
import '../models/player_media.dart';
import '../models/player_settings.dart';
import 'display_mode_service.dart';
import 'pigeon/native_player.g.dart';
import 'player_engine.dart';

/// Motor de vídeo propio sobre el reproductor nativo de Android.
///
/// Soporta Media3 (`ExoPlayer`) como motor principal y `MediaPlayer` como
/// alternativa o respaldo automático mediante Pigeon (`pigeons/native_player.dart`).
class NativeAndroidPlayerEngine extends PlayerEngine {
  /// Código que envía ExoPlayer cuando ya agotó todos los decodificadores.
  static const int _decoderRecoveryFailedCode = -7001;

  /// Aviso nativo de que no llegó la superficie `SurfaceView` a tiempo.
  static const int _surfaceFallbackCode = -7002;

  NativeAndroidPlayerEngine(
    super.settings, {
    DisplayModeService? displayModeService,
    NativePlayerHostApi? hostApi,
    Stream<NativePlayerEvent>? events,
    NativePlayerEngineType? preferredEngine,
    NativeVideoOutput? videoOutput,
    this.enableFallbackEngine = true,
    int? bufferSeconds,
  }) : preferredEngine = preferredEngine ?? _resolveEngine(settings),
       bufferSeconds = bufferSeconds ?? settings.bufferSeconds,
       _displayModeService = displayModeService ?? DisplayModeService(),
       _api = hostApi ?? NativePlayerHostApi(),
       _eventStream = events ?? streamPlayerEvents(),
       _videoOutput = ValueNotifier(
         videoOutput ?? NativeVideoOutput.nativeSurface,
       );

  final NativePlayerHostApi _api;
  final Stream<NativePlayerEvent> _eventStream;
  final DisplayModeService _displayModeService;
  final NativePlayerEngineType preferredEngine;
  final bool enableFallbackEngine;
  final int bufferSeconds;

  static NativePlayerEngineType _resolveEngine(PlayerSettings settings) {
    return settings.androidEngine == AndroidPlayerEngine.mediaPlayer
        ? NativePlayerEngineType.mediaPlayer
        : NativePlayerEngineType.exoPlayer;
  }

  StreamSubscription<NativePlayerEvent>? _eventSubscription;

  final ValueNotifier<Duration> _position = ValueNotifier(Duration.zero);
  final ValueNotifier<Duration> _duration = ValueNotifier(Duration.zero);
  final ValueNotifier<Duration> _buffered = ValueNotifier(Duration.zero);
  final ValueNotifier<bool> _playing = ValueNotifier(false);
  final ValueNotifier<bool> _buffering = ValueNotifier(true);
  final ValueNotifier<bool> _completed = ValueNotifier(false);
  final ValueNotifier<String?> _error = ValueNotifier(null);
  final ValueNotifier<PlayerVideoSize?> _videoSize = ValueNotifier(null);
  final ValueNotifier<List<PlayerTrack>> _audioTracks = ValueNotifier(const []);
  final ValueNotifier<List<PlayerTrack>> _subtitleTracks = ValueNotifier(
    const [],
  );
  final ValueNotifier<String?> _selectedAudioTrackId = ValueNotifier(null);
  final ValueNotifier<String?> _selectedSubtitleTrackId = ValueNotifier(null);
  final ValueNotifier<int?> _textureId = ValueNotifier(null);
  final ValueNotifier<NativeVideoOutput> _videoOutput;

  bool _disposed = false;
  bool _textureRequested = false;
  bool _opened = false;
  bool _displayModeAppliedForSession = false;
  bool _fallbackAttempted = false;
  bool _isPrepared = false;
  bool _autoPlayPending = false;
  Timer? _autoPlayTimer;

  Uri? _currentUri;
  Duration? _currentStartAt;
  late NativePlayerEngineType _activeEngineType = preferredEngine;
  Duration _lastEmittedPosition = Duration.zero;
  Duration _lastEmittedBuffered = Duration.zero;

  @override
  ValueListenable<Duration> get position => _position;

  @override
  ValueListenable<Duration> get duration => _duration;

  @override
  ValueListenable<Duration> get buffered => _buffered;

  @override
  ValueListenable<bool> get playing => _playing;

  @override
  ValueListenable<bool> get buffering => _buffering;

  @override
  ValueListenable<bool> get completed => _completed;

  @override
  ValueListenable<String?> get error => _error;

  @override
  ValueListenable<PlayerVideoSize?> get videoSize => _videoSize;

  @override
  ValueListenable<List<PlayerTrack>> get audioTracks => _audioTracks;

  @override
  ValueListenable<List<PlayerTrack>> get subtitleTracks => _subtitleTracks;

  @override
  ValueListenable<String?> get selectedAudioTrackId => _selectedAudioTrackId;

  @override
  ValueListenable<String?> get selectedSubtitleTrackId =>
      _selectedSubtitleTrackId;

  @override
  Widget buildSurface() {
    return ValueListenableBuilder<NativeVideoOutput>(
      valueListenable: _videoOutput,
      builder: (context, output, _) {
        if (output == NativeVideoOutput.nativeSurface) {
          return ColoredBox(
            color: const Color(0xFF000000),
            child: AndroidView(
              viewType: 'animedb/native_player_view',
              creationParams: const <String, Object?>{},
              creationParamsCodec: const StandardMessageCodec(),
            ),
          );
        }
        return ValueListenableBuilder<int?>(
          valueListenable: _textureId,
          builder: (context, textureId, _) {
            // El id 0 es válido: Flutter empieza a numerar texturas en 0.
            if (textureId != null && textureId >= 0) {
              return Texture(textureId: textureId);
            }
            return const ColoredBox(color: Color(0xFF000000));
          },
        );
      },
    );
  }

  @override
  Future<void> open(Uri url, {Duration? startAt}) async {
    if (_disposed) {
      return;
    }
    _currentUri = url;
    _currentStartAt = startAt;
    _fallbackAttempted = false;
    _activeEngineType = preferredEngine;

    await _openWithEngine(url, engineType: _activeEngineType, startAt: startAt);
  }

  Future<void> _openWithEngine(
    Uri url, {
    required NativePlayerEngineType engineType,
    Duration? startAt,
  }) async {
    if (_disposed) {
      return;
    }
    _opened = true;
    _isPrepared = false;
    _displayModeAppliedForSession = false;
    _lastEmittedPosition = Duration.zero;
    _lastEmittedBuffered = Duration.zero;

    _error.value = null;
    _completed.value = false;
    _buffering.value = true;
    _position.value = Duration.zero;
    _duration.value = Duration.zero;
    _buffered.value = Duration.zero;
    _videoSize.value = null;
    _audioTracks.value = const [];
    _subtitleTracks.value = const [];
    _selectedAudioTrackId.value = null;
    _selectedSubtitleTrackId.value = null;

    _ensureListening();
    if (_videoOutput.value == NativeVideoOutput.flutterTexture) {
      await _ensureTexture();
      if (_disposed) {
        return;
      }
      // Si el motor de Flutter no ofrece texturas, se usa la vista nativa.
      if ((_textureId.value ?? -1) < 0) {
        _videoOutput.value = NativeVideoOutput.nativeSurface;
      }
    }

    final waitForDisplayMode =
        settings.matchDisplayMode && _displayModeService.isSupported;
    _autoPlayPending = waitForDisplayMode;
    _autoPlayTimer?.cancel();
    _autoPlayTimer = null;
    if (waitForDisplayMode) {
      _autoPlayTimer = Timer(
        const Duration(milliseconds: 2500),
        _releaseAutoPlay,
      );
    }

    try {
      await _api.open(
        NativePlayerOpenRequest(
          url: url.toString(),
          startAtMs: startAt?.inMilliseconds ?? 0,
          autoPlay: !waitForDisplayMode,
          matchDisplayMode: settings.matchDisplayMode,
          prefer1080p: settings.prefer1080p,
          engine: engineType,
          bufferSeconds: bufferSeconds.clamp(5, 120),
          output: _videoOutput.value,
          decoderName: settings.androidDecoder,
        ),
      );
      if (_disposed) {
        // Si la pantalla se cerró mientras se abría la fuente, liberar de
        // inmediato para no dejar la conexión abierta en segundo plano.
        try {
          await _api.release();
        } catch (_) {
          // La actividad puede haber desaparecido ya.
        }
      }
    } on MissingPluginException {
      _cancelAutoPlay();
      _handleNativeFailure(
        'El reproductor nativo no está disponible en esta plataforma.',
      );
    } on PlatformException catch (exception) {
      _cancelAutoPlay();
      _handleNativeFailure(_describePlatformError(exception));
    }
  }

  void _cancelAutoPlay() {
    _autoPlayPending = false;
    _autoPlayTimer?.cancel();
    _autoPlayTimer = null;
  }

  Future<void> _ensureTexture() async {
    if (_textureRequested || _disposed) {
      return;
    }
    _textureRequested = true;
    try {
      final id = await _api.createVideoTexture();
      if (_disposed) {
        return;
      }
      // El id 0 es válido; solo los negativos indican que no hay textura.
      _textureId.value = id >= 0 ? id : -1;
    } on MissingPluginException {
      _textureId.value = -1;
    } on PlatformException {
      _textureId.value = -1;
    } catch (_) {
      // Cualquier fallo de la textura cae en la vista nativa de respaldo.
      _textureId.value = -1;
    }
  }

  void _ensureListening() {
    if (_eventSubscription != null) {
      return;
    }
    _eventSubscription = _eventStream.listen(
      _handleEvent,
      onError: (Object error) {
        if (_disposed) {
          return;
        }
        _error.value = 'El reproductor nativo informó de un error.\n\n$error';
        _buffering.value = false;
      },
    );
  }

  void _handleEvent(NativePlayerEvent event) {
    if (_disposed) {
      return;
    }
    switch (event.type) {
      case NativePlayerEventType.prepared:
        _applyPrepared(event);
      case NativePlayerEventType.position:
        final positionMs = event.positionMs;
        if (positionMs != null) {
          final next = Duration(milliseconds: positionMs);
          final deltaMs =
              (next.inMilliseconds - _lastEmittedPosition.inMilliseconds).abs();
          if (deltaMs >= 200 || next == Duration.zero) {
            _lastEmittedPosition = next;
            if (_position.value != next) {
              _position.value = next;
            }
          }
        }
        final bufferedMs = event.bufferedMs;
        if (bufferedMs != null) {
          final nextBuffered = Duration(milliseconds: bufferedMs);
          final deltaBufferedMs =
              (nextBuffered.inMilliseconds -
                      _lastEmittedBuffered.inMilliseconds)
                  .abs();
          if (deltaBufferedMs >= 500 || nextBuffered == Duration.zero) {
            _lastEmittedBuffered = nextBuffered;
            if (_buffered.value != nextBuffered) {
              _buffered.value = nextBuffered;
            }
          }
        }
        final playing = event.playing;
        if (playing != null && _playing.value != playing) {
          _playing.value = playing;
        }
      case NativePlayerEventType.contentFps:
        final fps = event.contentFps;
        if (settings.matchDisplayMode && fps != null && fps > 0) {
          unawaited(_applyDisplayModeOnce(fps));
        }
      case NativePlayerEventType.buffering:
        final nextBuffering = event.buffering ?? false;
        if (_buffering.value != nextBuffering) {
          _buffering.value = nextBuffering;
        }
      case NativePlayerEventType.playing:
        final nextPlaying = event.playing ?? false;
        if (_playing.value != nextPlaying) {
          _playing.value = nextPlaying;
        }
      case NativePlayerEventType.completed:
        final nextCompleted = event.completed ?? false;
        if (_completed.value != nextCompleted) {
          _completed.value = nextCompleted;
        }
        if (_completed.value && _playing.value) {
          _playing.value = false;
        }
      case NativePlayerEventType.videoSize:
        final width = event.width ?? 0;
        final height = event.height ?? 0;
        if (width > 0 && height > 0) {
          final nextSize = PlayerVideoSize(width, height);
          if (_videoSize.value != nextSize) {
            _videoSize.value = nextSize;
          }
        }
      case NativePlayerEventType.tracks:
        _applyTracks(event.tracks);
      case NativePlayerEventType.error:
        if (event.extra == _decoderRecoveryFailedCode &&
            _tryFallbackEngine(allowAfterPrepared: true)) {
          return;
        }
        _cancelAutoPlay();
        final message = event.message?.trim();
        _handleNativeFailure(
          'No se pudo reproducir el vídeo. Comprueba que el servidor '
          'esté disponible y que el archivo exista.\n\n'
          '${message == null || message.isEmpty ? 'Error desconocido' : message}',
        );
      case NativePlayerEventType.info:
        if (event.extra == _surfaceFallbackCode) {
          _activateTextureFallback();
        }
        debugPrint('NativeAndroidPlayerEngine: ${event.message}');
    }
  }

  void _activateTextureFallback() {
    if (_disposed || _videoOutput.value == NativeVideoOutput.flutterTexture) {
      return;
    }
    debugPrint(
      'NativeAndroidPlayerEngine: SurfaceView no disponible; '
      'se usa textura Flutter',
    );
    _videoOutput.value = NativeVideoOutput.flutterTexture;
    unawaited(
      _ensureTexture().then((_) {
        if (_disposed) {
          return;
        }
        if ((_textureId.value ?? -1) < 0) {
          _handleNativeFailure(
            'No se pudo crear una superficie de vídeo compatible.',
          );
        }
      }),
    );
  }

  bool _tryFallbackEngine({bool allowAfterPrepared = false}) {
    if (!enableFallbackEngine || _fallbackAttempted) {
      return false;
    }
    if (_isPrepared && !allowAfterPrepared) {
      return false;
    }
    final uri = _currentUri;
    if (uri == null) {
      return false;
    }
    _fallbackAttempted = true;
    _activeEngineType = _activeEngineType == NativePlayerEngineType.exoPlayer
        ? NativePlayerEngineType.mediaPlayer
        : NativePlayerEngineType.exoPlayer;
    final currentPosition = _position.value;
    final restartAt = currentPosition > Duration.zero
        ? currentPosition
        : _currentStartAt;
    debugPrint(
      'NativeAndroidPlayerEngine: cambiando a motor de respaldo '
      '$_activeEngineType',
    );
    unawaited(
      _openWithEngine(uri, engineType: _activeEngineType, startAt: restartAt),
    );
    return true;
  }

  void _handleNativeFailure(String message) {
    _error.value = message;
    _buffering.value = false;
    _playing.value = false;
  }

  void _applyPrepared(NativePlayerEvent event) {
    _isPrepared = true;
    final durationMs = event.durationMs;
    if (durationMs != null && durationMs > 0) {
      _duration.value = Duration(milliseconds: durationMs);
    }
    final width = event.width ?? 0;
    final height = event.height ?? 0;
    if (width > 0 && height > 0) {
      _videoSize.value = PlayerVideoSize(width, height);
    }
    _applyTracks(event.tracks);
    _buffering.value = event.buffering ?? false;

    final fps = event.contentFps;
    if (settings.matchDisplayMode && fps != null && fps > 0) {
      unawaited(_applyDisplayModeOnce(fps));
    }
  }

  Future<void> _applyDisplayModeOnce(double fps) async {
    if (_disposed || _displayModeAppliedForSession) {
      return;
    }
    _displayModeAppliedForSession = true;
    final size = _videoSize.value;
    await _applyDisplayMode(
      contentFps: fps,
      width: size?.width ?? 0,
      height: size?.height ?? 0,
    );
    _releaseAutoPlay();
  }

  void _releaseAutoPlay() {
    if (_disposed || !_autoPlayPending) {
      return;
    }
    _autoPlayPending = false;
    _autoPlayTimer?.cancel();
    _autoPlayTimer = null;
    unawaited(play());
  }

  Future<void> _applyDisplayMode({
    required double contentFps,
    required int width,
    required int height,
  }) async {
    if (_disposed) {
      return;
    }
    try {
      final modes = await _displayModeService.supportedModes();
      if (modes.isEmpty || _disposed) {
        return;
      }
      final selected = DisplayModeSelector.select(
        modes: modes,
        contentFps: contentFps,
        videoWidth: width,
        videoHeight: height,
        prefer1080p: settings.prefer1080p,
      );
      if (selected != null && !_disposed) {
        await _displayModeService.applyMode(selected);
        debugPrint(
          'NativeAndroidPlayerEngine: modo ${selected.width}x'
          '${selected.height} @ ${selected.refreshRate} Hz',
        );
      }
    } catch (exception) {
      debugPrint('NativeAndroidPlayerEngine: modo de pantalla: $exception');
    }
  }

  void _applyTracks(NativePlayerTracks? tracks) {
    if (tracks == null) {
      return;
    }
    _audioTracks.value = List.unmodifiable([
      for (final track in tracks.audio)
        _toPlayerTrack(track, PlayerTrackType.audio),
    ]);
    _subtitleTracks.value = List.unmodifiable([
      for (final track in tracks.subtitle)
        _toPlayerTrack(track, PlayerTrackType.subtitle),
    ]);
    _selectedAudioTrackId.value = tracks.selectedAudioTrackId;
    _selectedSubtitleTrackId.value = tracks.selectedSubtitleTrackId;
  }

  PlayerTrack _toPlayerTrack(NativePlayerTrack track, PlayerTrackType type) {
    final label = track.label.trim();
    return PlayerTrack(
      id: track.id,
      type: type,
      label: label.isEmpty
          ? '${type == PlayerTrackType.audio ? 'Audio' : 'Subtítulo'} '
                '${track.id}'
          : label,
      language: track.language,
      selected: track.selected,
    );
  }

  @override
  Future<void> play() async {
    if (_disposed) {
      return;
    }
    await _invoke(_api.play);
  }

  @override
  Future<void> pause() async {
    if (_disposed) {
      return;
    }
    await _invoke(_api.pause);
  }

  @override
  Future<void> togglePlay() async {
    if (_disposed) {
      return;
    }
    if (_playing.value) {
      await pause();
    } else {
      await play();
    }
  }

  @override
  Future<void> seek(Duration target) async {
    if (_disposed) {
      return;
    }
    final max = _duration.value.inMilliseconds;
    final ms = max <= 0
        ? target.inMilliseconds
        : target.inMilliseconds.clamp(0, max).toInt();
    final next = Duration(milliseconds: ms);
    _lastEmittedPosition = next;
    _position.value = next;
    await _invoke(() => _api.seekTo(ms));
  }

  @override
  Future<void> seekBy(Duration delta) {
    return seek(_position.value + delta);
  }

  @override
  Future<void> setVolume(double value) async {
    if (_disposed) {
      return;
    }
    final clamped = (value / 100).clamp(0, 1).toDouble();
    await _invoke(() => _api.setVolume(clamped));
  }

  @override
  Future<void> setRate(double value) async {
    if (_disposed) {
      return;
    }
    await _invoke(() => _api.setRate(value.clamp(0.25, 4.0).toDouble()));
  }

  @override
  Future<void> selectAudioTrack(String id) async {
    if (_disposed) {
      return;
    }
    await _invoke(() => _api.selectAudioTrack(id));
    _selectedAudioTrackId.value = id;
  }

  @override
  Future<void> selectSubtitleTrack(String? id) async {
    if (_disposed) {
      return;
    }
    await _invoke(() => _api.selectSubtitleTrack(id));
    _selectedSubtitleTrackId.value = id;
  }

  @override
  Future<PlayerStats?> readStats() async {
    if (_disposed) {
      return null;
    }
    try {
      final stats = await _api.getStats();
      final width = stats.width;
      final height = stats.height;
      return PlayerStats(
        containerFps: _positive(stats.contentFps),
        displayFps: _positive(stats.displayFps),
        decoder: stats.decoder,
        codec: stats.codec,
        droppedFrames: stats.droppedFrames,
        decodedDroppedFrames: stats.decodedFrames,
        bufferedPercent: stats.bufferedPercent,
        cacheSeconds: stats.bufferSeconds,
        bandwidthKbps: stats.bandwidthKbps,
        videoSize: width > 0 && height > 0
            ? PlayerVideoSize(width, height)
            : _videoSize.value,
        renderer: stats.renderer,
        requestedEngine: stats.requestedEngine,
        activeEngine: stats.activeEngine,
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<void> _invoke(Future<void> Function() action) async {
    try {
      await action();
    } on MissingPluginException {
      _error.value =
          'El reproductor nativo no está disponible en esta plataforma.';
    } on PlatformException catch (exception) {
      _error.value = _describePlatformError(exception);
    }
  }

  String _describePlatformError(PlatformException exception) {
    final detail = exception.message?.trim();
    if (detail == null || detail.isEmpty) {
      return 'El reproductor nativo devolvió un error '
          '(${exception.code}).';
    }
    return 'El reproductor nativo devolvió un error: $detail';
  }

  double? _positive(double? value) {
    if (value == null || !value.isFinite || value <= 0) {
      return null;
    }
    return value;
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _autoPlayTimer?.cancel();
    _autoPlayTimer = null;
    if (_opened) {
      try {
        await _api.release();
      } catch (_) {
        // La actividad puede haber desaparecido ya.
      }
    }
    await _eventSubscription?.cancel();
    _eventSubscription = null;
    if (_textureRequested) {
      try {
        await _api.releaseVideoTexture();
      } catch (_) {
        // La actividad puede haber desaparecido ya.
      }
    }
    await _displayModeService.restore();
    _position.dispose();
    _duration.dispose();
    _buffered.dispose();
    _playing.dispose();
    _buffering.dispose();
    _completed.dispose();
    _error.dispose();
    _videoSize.dispose();
    _audioTracks.dispose();
    _subtitleTracks.dispose();
    _selectedAudioTrackId.dispose();
    _selectedSubtitleTrackId.dispose();
    _textureId.dispose();
    _videoOutput.dispose();
  }
}
