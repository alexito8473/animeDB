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
      unawaited(_shutdown(session));
      return;
    }
    final previous = _session;
    _detach();
    if (previous != null) {
      final position = previous.engine.position.value;
      final duration = previous.engine.duration.value;
      // Cortar la conexión del reproductor anterior antes de persistir:
      // nunca debe quedar un vídeo abierto mientras se guarda el progreso.
      unawaited(_shutdown(previous));
      unawaited(_persistValues(previous, position, duration));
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
  ///
  /// La conexión de vídeo se cierra de inmediato; el guardado de progreso se
  /// hace después con la última posición capturada.
  Future<void> close({bool completed = false}) async {
    final session = _session;
    if (session == null) {
      return;
    }
    final position = session.engine.position.value;
    final duration = session.engine.duration.value;
    _detach();
    notifyListeners();
    await _shutdown(session);
    await _persistValues(session, position, duration, completed: completed);
  }

  Future<void> _persist(PlaybackSession session) async {
    final position = session.engine.position.value;
    final duration = session.engine.duration.value;
    await _persistValues(session, position, duration);
  }

  Future<void> _shutdown(PlaybackSession session) async {
    try {
      await session.engine.dispose();
    } catch (_) {
      // El motor puede haberse cerrado ya; la conexión queda liberada.
    }
  }

  void _detach() {
    _saveTimer?.cancel();
    _saveTimer = null;
    final session = _session;
    session?.engine.completed.removeListener(_onCompleted);
    _session = null;
    _visible = false;
  }

  Future<void> _persistValues(
    PlaybackSession session,
    Duration position,
    Duration duration, {
    bool completed = false,
  }) async {
    if (!completed && position <= Duration.zero) {
      return;
    }
    if (completed ||
        (duration > Duration.zero &&
            position > duration - const Duration(seconds: 15))) {
      final resolvedPosition = position > Duration.zero ? position : duration;
      await _progressStore.clear(session.request.resumeKey);
      await session.onProgress?.call(resolvedPosition, duration, true);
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
    unawaited(close(completed: true));
  }

  @override
  void dispose() {
    _disposed = true;
    _saveTimer?.cancel();
    final session = _session;
    _detach();
    if (session != null) {
      unawaited(_shutdown(session));
    }
    super.dispose();
  }
}
