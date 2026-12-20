import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/player_settings.dart';

/// Preferencias del reproductor, persistentes en el dispositivo.
class PlayerPreferences extends ChangeNotifier {
  PlayerPreferences(this._preferences);

  static const String _matchDisplayModeKey =
      'animedb.player.match_display_mode';

  static const String _activeMiniPlayer = 'animedb.activeMiniPlayer';
  static const String _prefer1080pKey = 'animedb.player.prefer_1080p';
  static const String _showStatsKey = 'animedb.player.show_stats';
  static const String _autoPlayNextKey = 'animedb.player.auto_play_next';
  static const String _bufferMbKey = 'animedb.player.buffer_mb';
  static const String _bufferSecondsKey =
      'animedb.player.android_buffer_seconds';
  static const String _androidEngineKey = 'animedb.player.android_engine';
  static const String _androidDecoderKey = 'animedb.player.android_decoder';
  static const String _subtitleScaleKey = 'animedb.player.subtitle_scale';

  final SharedPreferences _preferences;

  bool get matchDisplayMode =>
      _preferences.getBool(_matchDisplayModeKey) ?? true;

  bool get activeMiniPlayer =>
      _preferences.getBool(_activeMiniPlayer) ?? false;

  bool get prefer1080p => _preferences.getBool(_prefer1080pKey) ?? true;

  bool get showStats => _preferences.getBool(_showStatsKey) ?? false;

  bool get autoPlayNext => _preferences.getBool(_autoPlayNextKey) ?? true;

  int get bufferMb => _normalizeBuffer(_preferences.getInt(_bufferMbKey) ?? 64);

  int get bufferSeconds =>
      _normalizeBufferSeconds(_preferences.getInt(_bufferSecondsKey) ?? 30);

  AndroidPlayerEngine get androidEngine {
    final raw = _preferences.getString(_androidEngineKey);
    return raw == 'mediaPlayer'
        ? AndroidPlayerEngine.mediaPlayer
        : AndroidPlayerEngine.exoPlayer;
  }

  String? get androidDecoder {
    final raw = _preferences.getString(_androidDecoderKey)?.trim();
    return raw == null || raw.isEmpty ? null : raw;
  }

  double get subtitleScale =>
      _normalizeScale(_preferences.getDouble(_subtitleScaleKey) ?? 1);

  PlayerSettings get snapshot => PlayerSettings(
    matchDisplayMode: matchDisplayMode,
    prefer1080p: prefer1080p,
    showStats: showStats,
    autoPlayNext: autoPlayNext,
    bufferMb: bufferMb,
    bufferSeconds: bufferSeconds,
    androidEngine: androidEngine,
    androidDecoder: androidDecoder,
    subtitleScale: subtitleScale,
  );

  Future<void> setMatchDisplayMode(bool value) =>
      _setBool(_matchDisplayModeKey, value);

  Future<void> setActiveMiniPlayer(bool value) =>
      _setBool(_activeMiniPlayer, value);

  Future<void> setPrefer1080p(bool value) => _setBool(_prefer1080pKey, value);

  Future<void> setShowStats(bool value) => _setBool(_showStatsKey, value);

  Future<void> setAutoPlayNext(bool value) => _setBool(_autoPlayNextKey, value);

  Future<void> setBufferMb(int value) async {
    final normalized = _normalizeBuffer(value);
    if (_preferences.getInt(_bufferMbKey) == normalized) {
      return;
    }
    await _preferences.setInt(_bufferMbKey, normalized);
    notifyListeners();
  }

  Future<void> setBufferSeconds(int value) async {
    final normalized = _normalizeBufferSeconds(value);
    if ((_preferences.getInt(_bufferSecondsKey) ?? 30) == normalized) {
      return;
    }
    await _preferences.setInt(_bufferSecondsKey, normalized);
    notifyListeners();
  }

  Future<void> setAndroidEngine(AndroidPlayerEngine value) async {
    final raw = value == AndroidPlayerEngine.mediaPlayer
        ? 'mediaPlayer'
        : 'exoPlayer';
    if ((_preferences.getString(_androidEngineKey) ?? 'exoPlayer') == raw) {
      return;
    }
    await _preferences.setString(_androidEngineKey, raw);
    notifyListeners();
  }

  Future<void> setAndroidDecoder(String? value) async {
    final normalized = value?.trim();
    if (normalized == null || normalized.isEmpty) {
      if (!_preferences.containsKey(_androidDecoderKey)) {
        return;
      }
      await _preferences.remove(_androidDecoderKey);
      notifyListeners();
      return;
    }
    if (_preferences.getString(_androidDecoderKey) == normalized) {
      return;
    }
    await _preferences.setString(_androidDecoderKey, normalized);
    notifyListeners();
  }

  Future<void> setSubtitleScale(double value) async {
    final normalized = _normalizeScale(value);
    if ((_preferences.getDouble(_subtitleScaleKey) ?? 1) == normalized) {
      return;
    }
    await _preferences.setDouble(_subtitleScaleKey, normalized);
    notifyListeners();
  }

  Future<void> _setBool(String key, bool value) async {
    if (_preferences.getBool(key) == value) {
      return;
    }
    await _preferences.setBool(key, value);
    notifyListeners();
  }

  static int _normalizeBuffer(int value) {
    if (value <= 32) {
      return 32;
    }
    if (value <= 64) {
      return 64;
    }
    return 128;
  }

  static int _normalizeBufferSeconds(int value) {
    if (value <= 15) {
      return 15;
    }
    if (value <= 30) {
      return 30;
    }
    return 60;
  }

  static double _normalizeScale(double value) {
    const options = <double>[0.85, 1, 1.15, 1.3];
    var best = options.first;
    var distance = (best - value).abs();
    for (final option in options.skip(1)) {
      final candidate = (option - value).abs();
      if (candidate < distance) {
        best = option;
        distance = candidate;
      }
    }
    return best;
  }
}
