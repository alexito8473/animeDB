import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/display_mode.dart';
import 'pigeon/native_player.g.dart';

/// Puente con Android para cambiar el modo de pantalla del televisor.
///
/// El contrato lo genera Pigeon (`pigeons/native_player.dart`). En el resto de
/// plataformas todas las operaciones son no-op.
class DisplayModeService {
  DisplayModeService({
    DisplayModeHostApi? api,
    this.autoSwitchEnabled = false,
    this.supportedOverride,
  }) : _api = api ?? DisplayModeHostApi();

  final DisplayModeHostApi _api;
  final bool autoSwitchEnabled;
  final bool? supportedOverride;

  DisplayModeOption? _appliedMode;
  List<DisplayModeOption>? _cachedModes;
  bool _applyingMode = false;
  bool _warned = false;

  DisplayModeOption? get appliedMode => _appliedMode;

  bool get isSupported =>
      supportedOverride ??
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  Future<List<DisplayModeOption>> supportedModes({
    bool forceRefresh = false,
  }) async {
    if (!isSupported) {
      return const [];
    }
    if (!forceRefresh && _cachedModes != null) {
      return _cachedModes!;
    }
    try {
      final raw = await _api.supportedModes();
      final parsed = raw
          .map(
            (mode) => DisplayModeOption(
              id: mode.id,
              width: mode.width,
              height: mode.height,
              refreshRate: mode.refreshRate,
            ),
          )
          .toList(growable: false);
      _cachedModes = parsed;
      return parsed;
    } on MissingPluginException {
      _warnOnce('El canal de modos de pantalla no está disponible.');
      return const [];
    } on PlatformException catch (error) {
      _warnOnce('No se pudieron leer los modos de pantalla: $error');
      return const [];
    }
  }

  /// Aplica el modo que mejor encaja con el vídeo.
  ///
  /// Devuelve el modo aplicado o `null` si no se cambió nada.
  Future<DisplayModeOption?> applyForContent({
    required double contentFps,
    required int videoWidth,
    required int videoHeight,
    bool prefer1080p = false,
  }) async {
    if (!isSupported || !autoSwitchEnabled) {
      return null;
    }

    final modes = await supportedModes();
    if (modes.isEmpty) {
      return null;
    }

    final selected = DisplayModeSelector.select(
      modes: modes,
      contentFps: contentFps,
      videoWidth: videoWidth,
      videoHeight: videoHeight,
      prefer1080p: prefer1080p,
    );
    if (selected == null) {
      return null;
    }

    return applyMode(selected);
  }

  /// Aplica un modo de pantalla concreto.
  ///
  /// Devuelve el modo aplicado o `null` si el televisor no lo aceptó.
  Future<DisplayModeOption?> applyMode(DisplayModeOption mode) async {
    if (!isSupported || _applyingMode) {
      return null;
    }
    if (_appliedMode == mode) {
      return mode;
    }
    _applyingMode = true;
    try {
      final changed = await _api.setMode(mode.id);
      if (!changed) {
        return null;
      }
      _appliedMode = mode;
      return mode;
    } on MissingPluginException {
      _warnOnce('El canal de modos de pantalla no está disponible.');
      return null;
    } on PlatformException catch (error) {
      _warnOnce('No se pudo cambiar el modo de pantalla: $error');
      return null;
    } finally {
      _applyingMode = false;
    }
  }

  /// Restaura el modo que tenía el televisor antes de reproducir.
  Future<void> restore() async {
    if (!isSupported || _appliedMode == null) {
      return;
    }
    try {
      await _api.restoreMode();
    } on MissingPluginException {
      _warnOnce('El canal de modos de pantalla no está disponible.');
    } on PlatformException catch (error) {
      _warnOnce('No se pudo restaurar el modo de pantalla: $error');
    } finally {
      _appliedMode = null;
    }
  }

  void _warnOnce(String message) {
    if (_warned) {
      return;
    }
    _warned = true;
    debugPrint('DisplayModeService: $message');
  }
}
