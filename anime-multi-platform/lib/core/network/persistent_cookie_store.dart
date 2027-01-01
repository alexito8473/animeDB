import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cookies persistentes para las sesiones de AnimeDB.
///
/// El backend usa cookies HttpOnly para la cuenta pública y para el panel de
/// administración. En móvil, escritorio y TV hay que reenviarlas a mano, así
/// que se guardan en `SharedPreferences` y se restauran al arrancar.
///
/// En web el navegador gestiona las cookies (con `withCredentials`), por lo que
/// aquí no se almacenan ni se envían cabeceras manuales.
class PersistentCookieStore {
  PersistentCookieStore(this._preferences) {
    _load();
  }

  static const String _storageKey = 'animedb.cookies.v1';

  final SharedPreferences _preferences;

  /// La clave incluye nombre, dominio y ruta para que dos cookies con el mismo
  /// nombre pero distinta ruta (por ejemplo `/` y `/api`) no se pisen.
  final Map<String, _StoredCookie> _cookies = {};

  /// Serializa las escrituras en `SharedPreferences` para que dos respuestas
  /// concurrentes (por ejemplo CSRF y login) no se guarden fuera de orden.
  Future<void> _writeQueue = Future<void>.value();

  void _load() {
    final raw = _preferences.getString(_storageKey);
    if (raw == null || raw.isEmpty) {
      return;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return;
      }
      for (final entry in decoded.entries) {
        final value = entry.value;
        if (value is! Map) {
          continue;
        }
        final cookie = _StoredCookie.fromJson(
          entry.key.toString(),
          value.cast<String, dynamic>(),
        );
        if (cookie != null) {
          _cookies[cookie.storageKey] = cookie;
        }
      }
      // Versiones anteriores guardaban las cookies sin dominio. Si ya existe
      // una cookie moderna con el mismo nombre, la heredada se descarta para
      // no enviar dos valores del mismo nombre (el servidor leería el primero).
      final modernNames = _cookies.values
          .where((cookie) => cookie.domain?.isNotEmpty ?? false)
          .map((cookie) => cookie.name)
          .toSet();
      if (modernNames.isNotEmpty) {
        var changed = false;
        final legacyKeys = _cookies.entries
            .where(
              (entry) =>
                  (entry.value.domain == null ||
                      entry.value.domain!.isEmpty) &&
                  modernNames.contains(entry.value.name),
            )
            .map((entry) => entry.key)
            .toList(growable: false);
        for (final key in legacyKeys) {
          changed = _cookies.remove(key) != null || changed;
        }
        if (changed) {
          unawaited(_persist());
        }
      }
    } catch (_) {
      _cookies.clear();
    }
  }

  Future<void> _persist() {
    final payload = <String, dynamic>{
      for (final cookie in _cookies.values) cookie.storageKey: cookie.toJson(),
    };
    final encoded = jsonEncode(payload);
    final result = _writeQueue.then((_) async {
      await _preferences.setString(_storageKey, encoded);
    });
    // La cola nunca debe quedar rota por un error de una escritura anterior.
    _writeQueue = result.catchError((_) {});
    return result;
  }

  /// Cabecera `Cookie` con las cookies vigentes para [uri].
  String? headerFor(Uri uri) {
    if (kIsWeb) {
      return null;
    }
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      return null;
    }
    _removeExpired();

    final path = uri.path.isEmpty ? '/' : uri.path;
    final host = uri.host.toLowerCase();
    final secureTransport = uri.scheme == 'https';

    final matching = _cookies.values.where((cookie) {
      if (cookie.secure && !secureTransport) {
        return false;
      }
      if (!_pathMatches(path, cookie.path)) {
        return false;
      }
      return _domainMatches(host, cookie);
    }).toList();

    if (matching.isEmpty) {
      return null;
    }

    // Las cookies con una ruta más específica van primero (RFC 6265 §5.4).
    matching.sort((a, b) => b.path.length.compareTo(a.path.length));

    return matching
        .map((cookie) => '${cookie.name}=${cookie.value}')
        .join('; ');
  }

  bool _pathMatches(String requestPath, String cookiePath) {
    if (requestPath == cookiePath) {
      return true;
    }
    if (!requestPath.startsWith(cookiePath)) {
      return false;
    }
    // `/api` no debe coincidir con `/api2`; sí con `/api/media`.
    return cookiePath.endsWith('/') ||
        requestPath.codeUnitAt(cookiePath.length) == 0x2F;
  }

  bool _domainMatches(String host, _StoredCookie cookie) {
    final domain = cookie.domain;
    if (domain == null || domain.isEmpty) {
      return true;
    }
    final normalized = domain.toLowerCase().replaceFirst(RegExp(r'^\.'), '');
    if (cookie.hostOnly) {
      return host == normalized;
    }
    return host == normalized || host.endsWith('.$normalized');
  }

  /// Guarda o elimina las cookies que llegaron en una respuesta.
  Future<void> saveFromResponse(Response<dynamic> response) async {
    if (kIsWeb) {
      return;
    }
    final requestUri = response.requestOptions.uri;
    final setCookies = <String>[];
    for (final entry in response.headers.map.entries) {
      if (entry.key.toLowerCase() != 'set-cookie') {
        continue;
      }
      for (final value in entry.value) {
        // Dio puede unir varias cabeceras Set-Cookie con comas en algunos
        // clientes; se respeta cada elemento ya separado por el adaptador.
        if (value.trim().isNotEmpty) {
          setCookies.add(value);
        }
      }
    }
    if (setCookies.isEmpty) {
      return;
    }

    var changed = false;
    for (final header in setCookies) {
      final parsed = _parseSetCookie(header, requestUri);
      if (parsed == null) {
        continue;
      }
      if (parsed.deleted) {
        final exactRemoved = _cookies.remove(parsed.storageKey) != null;
        final fallbackRemoved = _removeMatching(parsed);
        changed = exactRemoved || fallbackRemoved || changed;
      } else {
        // Una cookie heredada sin dominio del mismo nombre queda obsoleta en
        // cuanto el servidor emite una nueva; si se conservara, la cabecera
        // Cookie llevaría dos valores y el backend leería el antiguo.
        final legacyKeys = _cookies.entries
            .where(
              (entry) =>
                  entry.value.name == parsed.name &&
                  (entry.value.domain == null ||
                      entry.value.domain!.isEmpty),
            )
            .map((entry) => entry.key)
            .toList(growable: false);
        for (final key in legacyKeys) {
          _cookies.remove(key);
        }
        _cookies[parsed.storageKey] = parsed;
        changed = true;
      }
    }
    if (changed) {
      await _persist();
    }
  }

  bool _removeMatching(_StoredCookie target) {
    final keys = _cookies.entries
        .where((entry) {
          final cookie = entry.value;
          if (cookie.name != target.name) {
            return false;
          }
          if (target.domain == null || target.domain!.isEmpty) {
            return true;
          }
          final targetDomain = target.domain!.toLowerCase().replaceFirst(
            RegExp(r'^\.'),
            '',
          );
          final cookieDomain = cookie.domain?.toLowerCase().replaceFirst(
            RegExp(r'^\.'),
            '',
          );
          return cookieDomain == null ||
              cookieDomain.isEmpty ||
              cookieDomain == targetDomain;
        })
        .map((entry) => entry.key)
        .toList(growable: false);
    for (final key in keys) {
      _cookies.remove(key);
    }
    return keys.isNotEmpty;
  }

  Future<void> removeAll(Set<String> names) async {
    var changed = false;
    final keys = _cookies.entries
        .where((entry) => names.contains(entry.value.name))
        .map((entry) => entry.key)
        .toList(growable: false);
    for (final key in keys) {
      changed = _cookies.remove(key) != null || changed;
    }
    if (changed) {
      await _persist();
    }
  }

  Future<void> clear() async {
    if (_cookies.isEmpty) {
      return;
    }
    _cookies.clear();
    await _persist();
  }

  void _removeExpired() {
    final now = DateTime.now();
    final expired = _cookies.entries
        .where(
          (entry) =>
              entry.value.expiresAt != null &&
              entry.value.expiresAt!.isBefore(now),
        )
        .map((entry) => entry.key)
        .toList(growable: false);
    if (expired.isEmpty) {
      return;
    }
    for (final key in expired) {
      _cookies.remove(key);
    }
    // La limpieza se completa en la siguiente escritura; no bloquea la lectura.
    unawaited(_persist());
  }

  _StoredCookie? _parseSetCookie(String header, Uri requestUri) {
    final segments = header.split(';');
    if (segments.isEmpty) {
      return null;
    }
    final pair = segments.first;
    final equals = pair.indexOf('=');
    if (equals <= 0) {
      return null;
    }
    final name = pair.substring(0, equals).trim();
    final value = pair.substring(equals + 1).trim();
    if (name.isEmpty) {
      return null;
    }

    var path = _defaultPath(requestUri.path);
    String? domain;
    var hostOnly = false;
    var secure = false;
    DateTime? expiresAt;
    var maxAgeZero = false;

    for (final segment in segments.skip(1)) {
      final trimmed = segment.trim();
      if (trimmed.isEmpty) {
        continue;
      }
      final separator = trimmed.indexOf('=');
      final key = (separator < 0 ? trimmed : trimmed.substring(0, separator))
          .toLowerCase();
      final rawValue = separator < 0
          ? ''
          : trimmed.substring(separator + 1).trim();
      switch (key) {
        case 'path':
          if (rawValue.startsWith('/')) {
            path = rawValue;
          }
        case 'domain':
          if (rawValue.isNotEmpty) {
            domain = rawValue.toLowerCase();
            hostOnly = false;
          }
        case 'secure':
          secure = true;
        case 'expires':
          expiresAt = _parseHttpDate(rawValue);
        case 'max-age':
          final seconds = int.tryParse(rawValue);
          if (seconds != null) {
            if (seconds <= 0) {
              maxAgeZero = true;
            } else {
              expiresAt = DateTime.now().add(Duration(seconds: seconds));
            }
          }
      }
    }

    if (domain == null || domain.isEmpty) {
      // Cookie de host (sin atributo Domain): solo se envía a ese host exacto.
      domain = requestUri.host.toLowerCase();
      hostOnly = true;
    } else {
      final bare = domain.replaceFirst(RegExp(r'^\.'), '');
      if (!_domainMatches(
        requestUri.host.toLowerCase(),
        _StoredCookie(
          name: name,
          value: value,
          path: path,
          domain: bare,
          hostOnly: false,
        ),
      )) {
        // El servidor intenta fijar una cookie para otro dominio: se rechaza.
        return null;
      }
    }

    final deleted =
        maxAgeZero || (expiresAt != null && expiresAt.isBefore(DateTime.now()));
    return _StoredCookie(
      name: name,
      value: value,
      path: path.isEmpty ? '/' : path,
      domain: domain,
      hostOnly: hostOnly,
      secure: secure,
      expiresAt: expiresAt,
      deleted: deleted,
    );
  }

  String _defaultPath(String requestPath) {
    if (requestPath.isEmpty || !requestPath.startsWith('/')) {
      return '/';
    }
    final lastSlash = requestPath.lastIndexOf('/');
    if (lastSlash <= 0) {
      return '/';
    }
    return requestPath.substring(0, lastSlash);
  }

  DateTime? _parseHttpDate(String value) {
    try {
      return DateTime.parse(value);
    } catch (_) {
      // Algunos servidores usan "Wed, 09 Jun 2021 10:18:14 GMT".
      try {
        return _httpDateParser.parse(value);
      } catch (_) {
        return null;
      }
    }
  }

  static final _httpDateParser = _HttpDateParser();
}

class _StoredCookie {
  const _StoredCookie({
    required this.name,
    required this.value,
    required this.path,
    this.domain,
    this.hostOnly = false,
    this.secure = false,
    this.expiresAt,
    this.deleted = false,
  });

  final String name;
  final String value;
  final String path;
  final String? domain;
  final bool hostOnly;
  final bool secure;
  final DateTime? expiresAt;
  final bool deleted;

  String get storageKey => '$name|${domain ?? ''}|$path';

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'value': value,
      'path': path,
      if (domain != null) 'domain': domain,
      if (hostOnly) 'hostOnly': true,
      if (secure) 'secure': true,
      if (expiresAt != null) 'expiresAt': expiresAt!.toIso8601String(),
    };
  }

  static _StoredCookie? fromJson(String name, Map<String, dynamic> json) {
    final value = json['value'];
    if (value is! String) {
      return null;
    }
    final expiresRaw = json['expiresAt'];
    final expiresAt = expiresRaw is String
        ? DateTime.tryParse(expiresRaw)
        : null;
    if (expiresAt != null && expiresAt.isBefore(DateTime.now())) {
      return null;
    }
    final domain =
        json['domain'] is String && (json['domain'] as String).isNotEmpty
        ? json['domain'] as String
        : null;
    return _StoredCookie(
      name: json['name'] is String && (json['name'] as String).isNotEmpty
          ? json['name'] as String
          : name,
      value: value,
      path: json['path'] is String && (json['path'] as String).isNotEmpty
          ? json['path'] as String
          : '/',
      domain: domain,
      hostOnly: json['hostOnly'] == true,
      secure: json['secure'] == true,
      expiresAt: expiresAt,
    );
  }
}

/// Parser mínimo de fechas HTTP (`EEE, dd MMM yyyy HH:mm:ss GMT`).
class _HttpDateParser {
  static const _months = {
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };

  DateTime? parse(String value) {
    final parts = value.replaceAll(',', '').split(RegExp(r'\s+'));
    if (parts.length < 5) {
      return null;
    }
    final day = int.tryParse(parts[1]);
    final month = _months[parts[2].toLowerCase()];
    final year = int.tryParse(parts[3]);
    final time = parts[4].split(':');
    if (day == null || month == null || year == null || time.length != 3) {
      return null;
    }
    final hour = int.tryParse(time[0]);
    final minute = int.tryParse(time[1]);
    final second = int.tryParse(time[2]);
    if (hour == null || minute == null || second == null) {
      return null;
    }
    return DateTime.utc(year, month, day, hour, minute, second);
  }
}
