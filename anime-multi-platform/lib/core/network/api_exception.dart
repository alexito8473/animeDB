import 'package:dio/dio.dart';

/// Error legible para la UI, independiente de Dio.
class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.validationErrors = const {},
  });

  final String message;
  final int? statusCode;
  final Map<String, String> validationErrors;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;

  factory ApiException.fromDio(DioException error) {
    final statusCode = error.response?.statusCode;
    final data = error.response?.data;
    final serverMessage = _serverMessage(data);
    final validationErrors = _validationErrors(data);

    final message = switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.transformTimeout =>
        'El servidor tardó demasiado en responder.',
      DioExceptionType.connectionError =>
        'No se pudo conectar con el servidor. Comprueba la URL y la red.',
      DioExceptionType.badCertificate =>
        'El certificado HTTPS del servidor no es válido.',
      DioExceptionType.cancel => 'La petición se canceló.',
      DioExceptionType.badResponse =>
        serverMessage ??
            (statusCode == 404
                ? 'No se encontró el recurso solicitado.'
                : 'El servidor respondió con un error ($statusCode).'),
      DioExceptionType.unknown =>
        serverMessage ?? 'No se pudo completar la petición.',
    };

    return ApiException(
      message,
      statusCode: statusCode,
      validationErrors: validationErrors,
    );
  }

  static String? _serverMessage(Object? data) {
    if (data is! Map) {
      return null;
    }
    for (final key in const ['message', 'error', 'detail']) {
      final value = data[key];
      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    return null;
  }

  static Map<String, String> _validationErrors(Object? data) {
    if (data is! Map) {
      return const {};
    }
    final raw = data['validationErrors'];
    if (raw is! Map) {
      return const {};
    }
    return {
      for (final entry in raw.entries)
        if (entry.value is String) entry.key.toString(): entry.value as String,
    };
  }

  @override
  String toString() => message;
}
