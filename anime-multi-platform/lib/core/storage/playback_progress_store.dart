import 'package:shared_preferences/shared_preferences.dart';

/// Guarda localmente la posición de reproducción por película o episodio.
class PlaybackProgressStore {
  PlaybackProgressStore(this._preferences);

  static const String _prefix = 'animedb.playback.';
  static const Duration _minimumSavedPosition = Duration(seconds: 5);

  final SharedPreferences _preferences;

  Future<Duration?> read(String key) async {
    final milliseconds = _preferences.getInt('$_prefix$key');
    if (milliseconds == null || milliseconds <= 0) {
      return null;
    }
    return Duration(milliseconds: milliseconds);
  }

  Future<void> save(String key, Duration position) async {
    if (position < _minimumSavedPosition) {
      return;
    }
    await _preferences.setInt('$_prefix$key', position.inMilliseconds);
  }

  Future<void> clear(String key) async {
    await _preferences.remove('$_prefix$key');
  }

  Future<void> clearAll() async {
    final keys = _preferences
        .getKeys()
        .where((key) => key.startsWith(_prefix))
        .toList(growable: false);
    await Future.wait(keys.map(_preferences.remove));
  }
}
