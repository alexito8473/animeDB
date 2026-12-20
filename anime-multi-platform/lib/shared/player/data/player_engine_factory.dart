import 'package:flutter/foundation.dart';

import '../models/player_settings.dart';
import 'media_kit_player_engine.dart';
import 'native_android_player_engine.dart';
import 'pigeon/native_player.g.dart';
import 'player_engine.dart';

/// Crea el motor adecuado para la plataforma actual.
///
/// Android y Android TV usan el reproductor nativo (ExoPlayer por defecto,
/// MediaPlayer seleccionable). Escritorio, iOS y web usan libmpv.
PlayerEngine createPlayerEngine(PlayerSettings settings) {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    final engine = switch (settings.androidEngine) {
      AndroidPlayerEngine.mediaPlayer => NativePlayerEngineType.mediaPlayer,
      AndroidPlayerEngine.exoPlayer => NativePlayerEngineType.exoPlayer,
    };
    return NativeAndroidPlayerEngine(
      settings,
      preferredEngine: engine,
      // Si se elige MediaPlayer explícitamente, no lo sustituimos por
      // ExoPlayer sin avisar. El respaldo automático solo aplica a ExoPlayer.
      enableFallbackEngine: engine == NativePlayerEngineType.exoPlayer,
      bufferSeconds: settings.bufferSeconds,
    );
  }
  return MediaKitPlayerEngine(settings);
}
