import 'dart:async';

import 'package:dio/dio.dart';

import '../config/app_config.dart';
import 'api_exception.dart';
import 'persistent_cookie_store.dart';
import 'web_http.dart';

/// Cliente HTTP único de la aplicación.
///
/// La URL se resuelve en cada petición, así que cambiarla desde Ajustes tiene
/// efecto inmediato sin recrear repositorios ni BLoCs.
///
/// Además de las peticiones GET del catálogo, expone las operaciones con
/// cuerpo que usan la cuenta pública y el panel de administración. Ambas
/// sesiones viven en cookies HttpOnly, por lo que el cliente conserva las
/// cookies entre arranques y añade el token CSRF que exige Spring Security.
class ApiClient {
  ApiClient(this._config, this._cookies)
    : _dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 15),
          sendTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 60),
          headers: const {'Accept': 'application/json'},
          responseType: ResponseType.json,
        ),
      ) {
    configureHttpClient(_dio);
  }

  final AppConfig _config;
  final PersistentCookieStore _cookies;
  final Dio _dio;

  String? _csrfToken;
  String _csrfHeader = 'X-XSRF-TOKEN';
  Future<void>? _csrfInFlight;

  /// Se invoca cuando el servidor responde 401 a una petición autenticada
  /// (por ejemplo, porque la sesión ha caducado). No se dispara en los
  /// intentos de inicio de sesión o registro.
  void Function(Uri uri)? onUnauthorized;

  /// Nombres de las cookies de sesión que se pueden limpiar al cerrar sesión.

  static const String sessionCookiesUser = 'ANIMEDB_ACCOUNT_SESSION';
  static const String sessionCookiesAdmin = 'ANIMEDB_SESSION';

  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) {
    return _request<T>(
      'GET',
      path,
      queryParameters: queryParameters,
      mutating: false,
    );
  }

  Future<Response<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) {
    return _request<T>(
      'POST',
      path,
      data: data,
      queryParameters: queryParameters,
      mutating: true,
    );
  }

  Future<Response<T>> put<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) {
    return _request<T>(
      'PUT',
      path,
      data: data,
      queryParameters: queryParameters,
      mutating: true,
    );
  }

  Future<Response<T>> delete<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) {
    return _request<T>(
      'DELETE',
      path,
      data: data,
      queryParameters: queryParameters,
      mutating: true,
    );
  }

  /// Envía un formulario multipart (subidas de imágenes, vídeos y subtítulos).
  Future<Response<T>> upload<T>(
    String method,
    String path, {
    required FormData data,
    Map<String, dynamic>? queryParameters,
  }) {
    return _request<T>(
      method,
      path,
      data: data,
      queryParameters: queryParameters,
      mutating: true,
    );
  }

  /// Elimina las cookies de sesión locales. El backend además las invalida.

  Future<void> clearSessionClient() {
    resetCsrf();
    return _cookies.removeAll({sessionCookiesUser});
  }

  Future<void> clearSessionAdmin() {
    resetCsrf();
    return _cookies.removeAll({sessionCookiesAdmin});
  }

  /// Descarta el token CSRF cacheado (por ejemplo tras un 403).
  void resetCsrf() {
    _csrfToken = null;
    _csrfInFlight = null;
  }

  Future<Response<T>> _request<T>(
    String method,
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    required bool mutating,
    bool retried = false,
  }) async {
    final uri = _resolve(path, queryParameters);
    final options = Options(method: method);

    if (mutating) {
      await _ensureCsrf();
      if (_csrfToken != null) {
        options.headers = {_csrfHeader: _csrfToken};
      }
    }

    final cookieHeader = _cookies.headerFor(uri);
    if (cookieHeader != null) {
      options.headers ??= {};
      options.headers!['Cookie'] = cookieHeader;
    }

    try {
      final response = await _dio.requestUri<T>(
        uri,
        data: data,
        options: options,
      );
      // Esperar la persistencia antes de devolver la respuesta: el login debe
      // dejar la cookie guardada en disco antes de que el llamador continúe.
      await _cookies.saveFromResponse(response);
      return response;
    } on DioException catch (error) {
      final errorResponse = error.response;
      if (errorResponse != null) {
        await _cookies.saveFromResponse(errorResponse);
      }
      final status = errorResponse?.statusCode;
      if (status == 401) {
        resetCsrf();
        if (!_isCredentialAttempt(uri.path)) {
          onUnauthorized?.call(uri);
        }
      }
      if (status == 403 && mutating && !retried) {
        resetCsrf();
        return _request<T>(
          method,
          path,
          data: data,
          queryParameters: queryParameters,
          mutating: mutating,
          retried: true,
        );
      }
      throw ApiException.fromDio(error);
    }
  }

  bool _isCredentialAttempt(String path) {
    return path.endsWith('/login') ||
        path.endsWith('/register') ||
        path.endsWith('/register-primary') ||
        path.endsWith('/forgot-password') ||
        path.endsWith('/reset-password');
  }

  Uri _resolve(String path, Map<String, dynamic>? queryParameters) {
    final normalizedPath = path.startsWith('/') ? path.substring(1) : path;
    final uri = _config.baseUri.resolve(normalizedPath);

    // `Uri.replace` solo acepta cadenas o listas de cadenas como valores de
    // consulta. Convertimos números y booleanos para no romper con parámetros
    // como `page: 0` o `size: 24`.
    final Map<String, dynamic>? cleanedQuery;
    if (queryParameters == null) {
      cleanedQuery = null;
    } else {
      cleanedQuery = {};
      for (final entry in queryParameters.entries) {
        final value = entry.value;
        if (value == null) {
          continue;
        }
        cleanedQuery[entry.key] = value is Iterable
            ? value.map((item) => '$item').toList(growable: false)
            : '$value';
      }
    }

    return cleanedQuery == null || cleanedQuery.isEmpty
        ? uri
        : uri.replace(
            queryParameters: {...uri.queryParameters, ...cleanedQuery},
          );
  }

  Future<void> _ensureCsrf() async {
    if (_csrfToken != null) {
      return;
    }
    final existing = _csrfInFlight;
    if (existing != null) {
      return existing;
    }
    final future = _fetchCsrf();
    _csrfInFlight = future;
    try {
      await future;
    } finally {
      _csrfInFlight = null;
    }
  }

  Future<void> _fetchCsrf() async {
    try {
      final csrfUri = _config.baseUri.resolve('api/auth/csrf');
      final cookie = _cookies.headerFor(csrfUri);
      final response = await _dio.getUri<Map<String, dynamic>>(
        csrfUri,
        options: Options(headers: {'Cookie': ?cookie}),
      );
      await _cookies.saveFromResponse(response);
      final data = response.data;
      final token = data?['token'];
      final header = data?['headerName'];
      if (token is String && token.isNotEmpty) {
        _csrfToken = token;
      }
      if (header is String && header.isNotEmpty) {
        _csrfHeader = header;
      }
    } on DioException {
      // Si falla, la petición mutadora se intentará igualmente: el servidor
      // devolverá un error legible en lugar de romper la UI.
    }
  }
}
