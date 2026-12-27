import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:media_kit/media_kit.dart' hide PlayerState;
import 'package:media_kit_video/media_kit_video.dart';

import '../models/display_mode.dart';
import '../models/player_media.dart';
import '../models/player_settings.dart';
import 'display_mode_service.dart';
import 'player_engine.dart';

/// Motor de reproducción para escritorio, iOS y web.
///
/// Conserva el decodificador libmpv que ya usa la aplicación; toda la interfaz,
/// el mando y el control de estado son propios. En Android se usa el motor
/// nativo `NativeAndroidPlayerEngine`.
class MediaKitPlayerEngine extends PlayerEngine {
  MediaKitPlayerEngine(
    PlayerSettings settings, {
    DisplayModeService? displayModeService,
    Player? player,
  }) : _displayModeService = displayModeService ?? DisplayModeService(),
       super(settings) {
    _player =
        player ??
        Player(
          configuration: PlayerConfiguration(
            bufferSize: settings.bufferBytes,
            title: 'AnimeDB',
          ),
        );
    _videoController = VideoController(_player);
    _volume.value = _player.state.volume;
    _listen();
  }

  final DisplayModeService _displayModeService;
  late final Player _player;
  late final VideoController _videoController;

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
  final ValueNotifier<double> _volume = ValueNotifier(100);

  final List<StreamSubscription<dynamic>> _subscriptions = [];
  bool _disposed = false;
  DateTime _lastPositionUpdate = DateTime.fromMillisecondsSinceEpoch(0);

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
    return Video(
      controller: _videoController,
      controls: NoVideoControls,
      fit: BoxFit.contain,
      wakelock: true,
      subtitleViewConfiguration: const SubtitleViewConfiguration(
        visible: false,
      ),
    );
  }

  void _listen() {
    _subscriptions.add(
      _player.stream.position.listen((value) {
        final now = DateTime.now();
        if (now.difference(_lastPositionUpdate) <
            const Duration(milliseconds: 200)) {
          return;
        }
        _lastPositionUpdate = now;
        _position.value = value;
      }),
    );
    _subscriptions.add(
      _player.stream.buffer.listen((value) {
        _buffered.value = value;
      }),
    );
    _subscriptions.add(
      _player.stream.duration.listen((value) {
        _duration.value = value;
      }),
    );
    _subscriptions.add(
      _player.stream.playing.listen((value) {
        _playing.value = value;
      }),
    );
    _subscriptions.add(
      _player.stream.buffering.listen((value) {
        _buffering.value = value;
      }),
    );
    _subscriptions.add(
      _player.stream.completed.listen((value) {
        _completed.value = value;
      }),
    );
    _subscriptions.add(
      _player.stream.volume.listen((value) {
        _volume.value = value;
      }),
    );
    _subscriptions.add(
      _player.stream.width.listen((value) {
        _updateVideoSize(value, _player.state.height);
      }),
    );
    _subscriptions.add(
      _player.stream.height.listen((value) {
        _updateVideoSize(_player.state.width, value);
      }),
    );
    _subscriptions.add(
      _player.stream.tracks.listen((tracks) {
        _applyTracks(tracks, _player.state.track);
      }),
    );
    _subscriptions.add(
      _player.stream.track.listen((track) {
        _applyTracks(_player.state.tracks, track);
      }),
    );
    _subscriptions.add(
      _player.stream.error.listen((message) {
        final trimmed = message.trim();
        if (trimmed.isEmpty) {
          return;
        }
        _buffering.value = false;
        _error.value =
            'No se pudo reproducir el vídeo. Comprueba que el servidor '
            'esté disponible y que el archivo exista.\n\n$trimmed';
      }),
    );
  }

  void _updateVideoSize(int? width, int? height) {
    if (width == null || height == null || width <= 0 || height <= 0) {
      return;
    }
    _videoSize.value = PlayerVideoSize(width, height);
  }

  void _applyTracks(Tracks tracks, Track current) {
    final audio = <PlayerTrack>[];
    for (final track in tracks.audio) {
      if (track.id == 'auto' || track.id == 'no') {
        continue;
      }
      audio.add(
        PlayerTrack(
          id: track.id,
          type: PlayerTrackType.audio,
          label: _trackLabel(track.title, track.language, 'Audio ${track.id}'),
          language: track.language,
          selected: current.audio.id == track.id,
        ),
      );
    }
    final subtitle = <PlayerTrack>[];
    for (final track in tracks.subtitle) {
      if (track.id == 'auto' || track.id == 'no') {
        continue;
      }
      subtitle.add(
        PlayerTrack(
          id: track.id,
          type: PlayerTrackType.subtitle,
          label: _trackLabel(
            track.title,
            track.language,
            'Subtítulo ${track.id}',
          ),
          language: track.language,
          selected: current.subtitle.id == track.id,
        ),
      );
    }
    _audioTracks.value = List.unmodifiable(audio);
    _subtitleTracks.value = List.unmodifiable(subtitle);
    _selectedAudioTrackId.value = current.audio.id;
    _selectedSubtitleTrackId.value = current.subtitle.id;
  }

  String _trackLabel(String? title, String? language, String fallback) {
    final cleanTitle = title?.trim();
    if (cleanTitle != null && cleanTitle.isNotEmpty) {
      return cleanTitle;
    }
    final cleanLanguage = language?.trim();
    if (cleanLanguage != null && cleanLanguage.isNotEmpty) {
      return cleanLanguage;
    }
    return fallback;
  }

  @override
  Future<void> open(Uri url, {Duration? startAt}) async {
    if (_disposed) {
      return;
    }
    _error.value = null;
    _completed.value = false;
    _buffering.value = true;
    _position.value = Duration.zero;
    _buffered.value = Duration.zero;
    try {
      // Descarga y cierra el medio anterior antes de abrir el nuevo.
      await _player.stop();
      if (_disposed) {
        return;
      }
      await _player.open(Media(url.toString()), play: false);
      if (_disposed) {
        return;
      }
      await _matchDisplayMode();
      if (_disposed) {
        return;
      }
      if (startAt != null && startAt > const Duration(seconds: 5)) {
        await _player.seek(startAt);
        if (_disposed) {
          return;
        }
      }
      await _player.play();
    } catch (exception) {
      if (_disposed) {
        return;
      }
      _error.value = 'No se pudo abrir el vídeo.\n\n$exception';
      _buffering.value = false;
    }
  }

  Future<void> _matchDisplayMode() async {
    if (!settings.matchDisplayMode || !_displayModeService.isSupported) {
      return;
    }
    final native = _player.platform;
    if (native is! NativePlayer) {
      return;
    }
    try {
      final raw = await native.getProperty(
        'container-fps',
        waitForInitialization: false,
      );
      final fps = double.tryParse(raw.trim()) ?? 0;
      if (fps <= 0) {
        return;
      }
      final modes = await _displayModeService.supportedModes();
      if (modes.isEmpty) {
        return;
      }
      final selected = DisplayModeSelector.select(
        modes: modes,
        contentFps: fps,
        videoWidth: _videoSize.value?.width ?? 0,
        videoHeight: _videoSize.value?.height ?? 0,
        prefer1080p: settings.prefer1080p,
      );
      if (selected == null) {
        return;
      }
      final applied = await _displayModeService.applyMode(selected);
      if (applied == null) {
        return;
      }
      debugPrint(
        'MediaKitPlayerEngine: contenido a ${fps.toStringAsFixed(3)} fps, '
        'pantalla ${applied.refreshRate.toStringAsFixed(3)} Hz',
      );
    } catch (exception) {
      debugPrint('MediaKitPlayerEngine: modo de pantalla: $exception');
    }
  }

  @override
  Future<void> play() async {
    if (!_disposed) {
      await _player.play();
    }
  }

  @override
  Future<void> pause() async {
    if (!_disposed) {
      await _player.pause();
    }
  }

  @override
  Future<void> togglePlay() async {
    if (_player.state.playing) {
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
    final clamped = max <= 0
        ? target
        : Duration(milliseconds: target.inMilliseconds.clamp(0, max).toInt());
    await _player.seek(clamped);
    _position.value = clamped;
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
    final clamped = value.clamp(0, 100).toDouble();
    await _player.setVolume(clamped);
    _volume.value = clamped;
  }

  @override
  Future<void> setRate(double value) async {
    if (!_disposed) {
      await _player.setRate(value.clamp(0.25, 4.0).toDouble());
    }
  }

  @override
  Future<void> selectAudioTrack(String id) async {
    if (_disposed) {
      return;
    }
    for (final track in _player.state.tracks.audio) {
      if (track.id == id) {
        await _player.setAudioTrack(track);
        return;
      }
    }
    if (id == 'auto') {
      await _player.setAudioTrack(AudioTrack.auto());
    }
  }

  @override
  Future<void> selectSubtitleTrack(String? id) async {
    if (_disposed) {
      return;
    }
    if (id == null) {
      await _player.setSubtitleTrack(SubtitleTrack.no());
      return;
    }
    for (final track in _player.state.tracks.subtitle) {
      if (track.id == id) {
        await _player.setSubtitleTrack(track);
        return;
      }
    }
  }

  @override
  Future<PlayerStats?> readStats() async {
    if (_disposed) {
      return null;
    }
    final native = _player.platform;
    if (native is! NativePlayer) {
      return PlayerStats(
        videoSize: _videoSize.value,
        containerFps: null,
        displayFps: null,
        decoder: 'libmpv',
        renderer: 'media_kit',
      );
    }
    const keys = <String>[
      'container-fps',
      'estimated-vf-fps',
      'display-fps',
      'hwdec-current',
      'video-codec',
      'video-params/w',
      'video-params/h',
      'vo-drop-frame-count',
      'decoder-frame-drop-count',
      'mistimed-frame-count',
      'demuxer-cache-duration',
      'cache-buffering-state',
      'avsync',
      'video-params/aspect',
    ];
    final values = <String, String>{};
    for (final key in keys) {
      try {
        values[key] = (await native.getProperty(
          key,
          waitForInitialization: false,
        )).trim();
      } catch (_) {
        // Algunas propiedades no existen en todas las versiones de mpv.
      }
    }
    final width = int.tryParse(values['video-params/w'] ?? '') ?? 0;
    final height = int.tryParse(values['video-params/h'] ?? '') ?? 0;
    return PlayerStats(
      containerFps: double.tryParse(values['container-fps'] ?? ''),
      displayFps: double.tryParse(values['display-fps'] ?? ''),
      decoder: values['hwdec-current'],
      codec: values['video-codec'],
      droppedFrames: int.tryParse(values['vo-drop-frame-count'] ?? ''),
      decodedDroppedFrames: int.tryParse(
        values['decoder-frame-drop-count'] ?? '',
      ),
      mistimedFrames: int.tryParse(values['mistimed-frame-count'] ?? ''),
      bufferedPercent: double.tryParse(values['cache-buffering-state'] ?? ''),
      cacheSeconds: double.tryParse(values['demuxer-cache-duration'] ?? ''),
      avSyncSeconds: double.tryParse(values['avsync'] ?? ''),
      videoSize: width > 0 && height > 0
          ? PlayerVideoSize(width, height)
          : _videoSize.value,
      renderer: 'media_kit',
    );
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    // Primero se detiene la reproducción para cerrar cuanto antes la conexión
    // de red; después se cancelan las suscripciones y se liberan recursos.
    try {
      await _player.stop();
    } catch (_) {
      // El reproductor puede no estar inicializado todavía.
    }
    for (final subscription in _subscriptions) {
      try {
        await subscription.cancel();
      } catch (_) {
        // La suscripción ya puede estar cerrada.
      }
    }
    try {
      await _player.dispose();
    } catch (_) {
      // mpv ya puede haberse liberado.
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
    _volume.dispose();
  }
}
