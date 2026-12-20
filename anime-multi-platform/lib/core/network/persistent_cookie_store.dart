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
  final Map<String, _StoredCookie> _cookies = {};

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
          _cookies[cookie.name] = cookie;
        }
      }
    } catch (_) {
      _cookies.clear();
    }
  }

  Future<void> _persist() async {
    final payload = <String, dynamic>{
      for (final cookie in _cookies.values) cookie.name: cookie.toJson(),
    };
    await _preferences.setString(_storageKey, jsonEncode(payload));
  }

  /// Cabecera `Cookie` con las cookies vigentes para [uri].
  String? headerFor(Uri uri) {
    if (kIsWeb) {
      return null;
    }
    _removeExpired();
    final path = uri.path.isEmpty ? '/' : uri.path;
    final parts = <String>[];
    for (final cookie in _cookies.values) {
      if (!path.startsWith(cookie.path)) {
        continue;
      }
      final domain = cookie.domain;
      if (domain != null &&
          domain.isNotEmpty &&
          !uri.host.endsWith(domain.replaceFirst(RegExp(r'^\.'), ''))) {
        continue;
      }
      parts.add('${cookie.name}=${cookie.value}');
    }
    return parts.isEmpty ? null : parts.join('; ');
  }

  /// Guarda o elimina las cookies que llegaron en una respuesta.
  Future<void> saveFromResponse(Response<dynamic> response) async {
    if (kIsWeb) {
      return;
    }
    final setCookies = response.headers.map['set-cookie'];
    if (setCookies == null || setCookies.isEmpty) {
      return;
    }
    var changed = false;
    for (final header in setCookies) {
      final parsed = _parseSetCookie(header);
      if (parsed == null) {
        continue;
      }
      if (parsed.deleted) {
        changed = _cookies.remove(parsed.name) != null || changed;
      } else {
        _cookies[parsed.name] = parsed;
        changed = true;
      }
    }
    if (changed) {
      await _persist();
    }
  }

  Future<void> removeAll(Set<String> names) async {
    var changed = false;
    for (final name in names) {
      changed = _cookies.remove(name) != null || changed;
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
    final expired = _cookies.values
        .where(
          (cookie) =>
              cookie.expiresAt != null && cookie.expiresAt!.isBefore(now),
        )
        .map((cookie) => cookie.name)
        .toList(growable: false);
    if (expired.isEmpty) {
      return;
    }
    for (final name in expired) {
      _cookies.remove(name);
    }
    // La limpieza se completa en la siguiente escritura; no bloquea la lectura.
    unawaited(_persist());
  }

  _StoredCookie? _parseSetCookie(String header) {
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

    var path = '/';
    String? domain;
    DateTime? expiresAt;
    var maxAgeZero = false;

    for (final segment in segments.skip(1)) {
      final trimmed = segment.trim();
      final separator = trimmed.indexOf('=');
      final key = (separator < 0 ? trimmed : trimmed.substring(0, separator))
          .toLowerCase();
      final rawValue = separator < 0
          ? ''
          : trimmed.substring(separator + 1).trim();
      switch (key) {
        case 'path':
          if (rawValue.isNotEmpty) {
            path = rawValue;
          }
        case 'domain':
          if (rawValue.isNotEmpty) {
            domain = rawValue;
          }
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

    final deleted =
        maxAgeZero || (expiresAt != null && expiresAt.isBefore(DateTime.now()));
    return _StoredCookie(
      name: name,
      value: value,
      path: path.isEmpty ? '/' : path,
      domain: domain,
      expiresAt: expiresAt,
      deleted: deleted,
    );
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
    this.expiresAt,
    this.deleted = false,
  });

  final String name;
  final String value;
  final String path;
  final String? domain;
  final DateTime? expiresAt;
  final bool deleted;

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'value': value,
      'path': path,
      if (domain != null) 'domain': domain,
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
    return _StoredCookie(
      name: json['name'] is String && (json['name'] as String).isNotEmpty
          ? json['name'] as String
          : name,
      value: value,
      path: json['path'] is String ? json['path'] as String : '/',
      domain: json['domain'] is String ? json['domain'] as String : null,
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
