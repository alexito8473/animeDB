import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/storage/playback_progress_store.dart';
import '../../../ui/domain/entities/player/playback_request.dart';
import '../data/player_engine.dart';

/// Reproducción que sobrevive a la pantalla completa.
///
/// Guarda el motor ya abierto, la petición original (título, carátula y clave
/// de progreso), la ruta desde la que se abrió y el último estado de la
/// interfaz que necesita recuperarse al volver a pantalla completa.
class PlaybackSession {
  const PlaybackSession({
    required this.engine,
    required this.request,
    required this.location,
    this.externalSubtitleUrl,
    this.volume = 100,
    this.rate = 1,
    this.onProgress,
  });

  final PlayerEngine engine;
  final PlaybackRequest request;

  /// Ruta del reproductor que se abre al pulsar «Ampliar».
  final String location;

  /// Subtítulo externo activo en el momento de minimizar, si lo había.
  final String? externalSubtitleUrl;

  final double volume;
  final double rate;

  /// Sincroniza el progreso con el servidor mientras la sesión está minimizada.
  final Future<void> Function(
    Duration position,
    Duration duration,
    bool completed,
  )?
  onProgress;
}

/// Mantiene una reproducción minimizada y su progreso local.
///
/// La pantalla completa entrega el motor al salir y lo recupera al volver.
/// Mientras la sesión vive aquí, el mini reproductor puede pausar, reanudar,
/// ampliar o cerrar sin perder la posición.
class PlaybackSessionController extends ChangeNotifier {
  PlaybackSessionController(this._progressStore);

  final PlaybackProgressStore _progressStore;

  PlaybackSession? _session;
  Timer? _saveTimer;
  bool _visible = false;
  bool _disposed = false;

  PlaybackSession? get session => _session;

  bool get isActive => _session != null;

  bool get isVisible => _visible && _session != null;

  /// Acepta un motor que la pantalla completa deja de poseer.
  ///
  /// La sesión queda oculta hasta que la pantalla anterior termina de
  /// desmontarse; así nunca hay dos superficies de vídeo a la vez.
  void handOff(PlaybackSession session) {
    if (_disposed) {
      unawaited(session.engine.dispose());
      return;
    }
    final previous = _session;
    _detach();
    if (previous != null) {
      unawaited(_persist(previous).whenComplete(previous.engine.dispose));
    }

    _session = session;
    _visible = false;
    session.engine.completed.addListener(_onCompleted);
    _saveTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _persist(session),
    );
    notifyListeners();
  }

  /// Muestra el mini reproductor cuando la pantalla completa ya no existe.
  void show() {
    if (_disposed || _session == null || _visible) {
      return;
    }
    _visible = true;
    notifyListeners();
  }

  void hide() {
    if (_disposed || !_visible) {
      return;
    }
    _visible = false;
    notifyListeners();
  }

  /// Recupera la sesión para volver a pantalla completa.
  ///
  /// Solo entrega reproducciones del mismo contenido. Si la clave no coincide
  /// la sesión sigue viva (el mini continúa oculto o visible) y devuelve
  /// `null`; [PlayerScreen] decide entonces si debe descartarla.
  PlaybackSession? takeFor(String resumeKey) {
    final session = _session;
    if (session == null || session.request.resumeKey != resumeKey) {
      return null;
    }
    final wasVisible = _visible;
    _detach();
    if (wasVisible) {
      scheduleMicrotask(notifyListeners);
    }
    return session;
  }

  /// Cierra la sesión si pertenece a otro contenido distinto de [resumeKey].
  Future<void> closeIfNot(String resumeKey) async {
    final session = _session;
    if (session == null || session.request.resumeKey == resumeKey) {
      return;
    }
    await close();
  }

  /// Guarda la posición y libera el motor.
  Future<void> close() async {
    final session = _session;
    if (session == null) {
      return;
    }
    await _persist(session);
    _detach();
    notifyListeners();
    await session.engine.pause();
    await session.engine.dispose();
  }

  void _detach() {
    _saveTimer?.cancel();
    _saveTimer = null;
    final session = _session;
    session?.engine.completed.removeListener(_onCompleted);
    _session = null;
    _visible = false;
  }

  Future<void> _persist(PlaybackSession session) async {
    final position = session.engine.position.value;
    final duration = session.engine.duration.value;
    if (position <= Duration.zero) {
      return;
    }
    if (duration > Duration.zero &&
        position > duration - const Duration(seconds: 15)) {
      await _progressStore.clear(session.request.resumeKey);
      await session.onProgress?.call(position, duration, true);
      return;
    }
    await _progressStore.save(session.request.resumeKey, position);
    await session.onProgress?.call(position, duration, false);
  }

  void _onCompleted() {
    final session = _session;
    if (session == null || !session.engine.completed.value) {
      return;
    }
    final position = session.engine.position.value;
    final duration = session.engine.duration.value;
    unawaited(
      session.onProgress?.call(
        position > Duration.zero ? position : duration,
        duration,
        true,
      ),
    );
    unawaited(close());
  }

  @override
  void dispose() {
    _disposed = true;
    _saveTimer?.cancel();
    final session = _session;
    _detach();
    if (session != null) {
      unawaited(session.engine.dispose());
    }
    super.dispose();
  }
}
