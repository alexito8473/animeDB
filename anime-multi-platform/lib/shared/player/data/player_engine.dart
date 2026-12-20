import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../models/player_media.dart';
import '../models/player_settings.dart';

/// Motor de reproducción común para todas las plataformas.
///
/// La interfaz es deliberadamente pequeña: la pantalla del reproductor solo
/// escucha notificadores y envía órdenes. Así la UI es idéntica en Android TV,
/// móvil y escritorio, y el decodificador puede ser nativo en cada sistema.
abstract class PlayerEngine {
  PlayerEngine(this.settings);

  final PlayerSettings settings;

  ValueListenable<Duration> get position;
  ValueListenable<Duration> get duration;
  ValueListenable<Duration> get buffered;
  ValueListenable<bool> get playing;
  ValueListenable<bool> get buffering;
  ValueListenable<bool> get completed;
  ValueListenable<String?> get error;
  ValueListenable<PlayerVideoSize?> get videoSize;
  ValueListenable<List<PlayerTrack>> get audioTracks;
  ValueListenable<List<PlayerTrack>> get subtitleTracks;
  ValueListenable<String?> get selectedAudioTrackId;
  ValueListenable<String?> get selectedSubtitleTrackId;

  /// Superficie de vídeo que debe insertarse en el árbol de widgets.
  Widget buildSurface();

  Future<void> open(Uri url, {Duration? startAt});

  Future<void> play();
  Future<void> pause();
  Future<void> togglePlay();
  Future<void> seek(Duration target);
  Future<void> seekBy(Duration delta);
  Future<void> setVolume(double value);
  Future<void> setRate(double value);
  Future<void> selectAudioTrack(String id);
  Future<void> selectSubtitleTrack(String? id);
  Future<PlayerStats?> readStats();
  Future<void> dispose();
}
