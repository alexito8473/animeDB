import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Configuración mutable de la aplicación.
///
/// La URL base puede cambiarse desde Ajustes sin recompilar. Se guarda en
/// `SharedPreferences` y se usa para resolver tanto las peticiones a la API
/// como las URLs relativas que devuelve el backend.
class AppConfig extends ChangeNotifier {
  AppConfig._(this._preferences, this._baseUri);

  static const String _preferencesKey = 'animedb.api_base_url';

  /// Valor inicial. Se puede sobrescribir al compilar con:
  /// `--dart-define=API_BASE_URL=https://mi-servidor:4000`
  static const String defaultApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://192.168.18.121:4000',
  );

  final SharedPreferences _preferences;
  Uri _baseUri;

  factory AppConfig.fromPreferences(SharedPreferences preferences) {
    final saved = preferences.getString(_preferencesKey);
    final raw = saved == null || saved.trim().isEmpty
        ? defaultApiBaseUrl
        : saved;
    final uri = _tryNormalize(raw) ?? _tryNormalize(defaultApiBaseUrl)!;
    return AppConfig._(preferences, uri);
  }

  Uri get baseUri => _baseUri;

  String get apiBaseUrl => _baseUri.toString();

  /// Normaliza una URL introducida por el usuario.
  ///
  /// Acepta `localhost:4000`, `http://servidor:4000` o una ruta base como
  /// `https://dominio/animedb`. Siempre termina la ruta en `/` para que
  /// `Uri.resolve` funcione de forma predecible.
  static Uri normalizeBaseUrl(String value) {
    var text = value.trim();
    if (text.isEmpty) {
      throw const FormatException('La URL no puede estar vacía.');
    }

    // Acepta también `https:192.168.1.10:4000` o `https:/servidor`, que es
    // como suelen escribirse las URLs al pegarlas desde un navegador.
    for (final scheme in const ['https:', 'http:']) {
      if (text.toLowerCase().startsWith(scheme) &&
          !text.toLowerCase().startsWith('$scheme//')) {
        final rest = text
            .substring(scheme.length)
            .replaceFirst(RegExp(r'^/+'), '');
        text = '$scheme//$rest';
        break;
      }
    }

    if (!text.contains('://')) {
      text = 'http://$text';
    }

    final uri = Uri.tryParse(text);
    if (uri == null ||
        !uri.hasScheme ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      throw const FormatException(
        'Introduce una URL válida, por ejemplo http://localhost:4000',
      );
    }

    var path = uri.path;
    if (!path.endsWith('/')) {
      path = '$path/';
    }

    return uri.replace(path: path, query: null, fragment: null);
  }

  static Uri? _tryNormalize(String value) {
    try {
      return normalizeBaseUrl(value);
    } on FormatException {
      return null;
    }
  }

  Future<void> updateBaseUrl(String value) async {
    final normalized = normalizeBaseUrl(value);
    if (normalized == _baseUri) {
      return;
    }

    _baseUri = normalized;
    await _preferences.setString(_preferencesKey, normalized.toString());
    notifyListeners();
  }

  /// Resuelve una URL absoluta o relativa devuelta por la API.
  Uri? resolveUrl(String? value) {
    if (value == null) {
      return null;
    }
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return null;
    }

    final parsed = Uri.tryParse(trimmed);
    if (parsed == null) {
      return null;
    }
    if (parsed.hasScheme) {
      return parsed;
    }
    return _baseUri.resolveUri(parsed);
  }
}
