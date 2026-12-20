import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferencia de apariencia de la aplicación: oscuro, claro o sistema.
class ThemeController extends ChangeNotifier {
  ThemeController(this._preferences) : _mode = _read(_preferences);

  static const String storageKey = 'animedb.theme_mode';

  final SharedPreferences _preferences;
  ThemeMode _mode;

  ThemeMode get mode => _mode;

  Future<void> setMode(ThemeMode mode) async {
    if (mode == _mode) {
      return;
    }
    _mode = mode;
    await _preferences.setString(storageKey, mode.name);
    notifyListeners();
  }

  static ThemeMode _read(SharedPreferences preferences) {
    return switch (preferences.getString(storageKey)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.system,
    };
  }
}
