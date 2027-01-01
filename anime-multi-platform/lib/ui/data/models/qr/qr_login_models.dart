import '../../../../core/utils/json_utils.dart';

/// Sección para la que se emite un código QR. La cuenta pública y la
/// administración son contextos independientes y sus códigos no se pueden
/// cruzar.
enum QrLoginKind {
  account('account'),
  admin('admin');

  const QrLoginKind(this.wireValue);

  final String wireValue;

  static QrLoginKind? fromWire(Object? value) {
    final normalized = value is String ? value.trim().toLowerCase() : '';
    for (final kind in values) {
      if (kind.wireValue == normalized) {
        return kind;
      }
    }
    return null;
  }
}

enum QrLoginStatus {
  pending,
  confirmed,
  expired;

  static QrLoginStatus? fromWire(Object? value) {
    final normalized = value is String ? value.trim().toUpperCase() : '';
    return switch (normalized) {
      'PENDING' => QrLoginStatus.pending,
      'CONFIRMED' => QrLoginStatus.confirmed,
      'EXPIRED' => QrLoginStatus.expired,
      _ => null,
    };
  }
}

/// Ticket emitido por el backend para mostrar un QR de inicio de sesión.
///
/// `claimToken` se queda en el dispositivo que muestra el QR y nunca se
/// codifica en la imagen. El backend lo exige para reclamar la sesión una vez
/// autorizada.
class QrLoginTicket {
  const QrLoginTicket({
    required this.ticket,
    required this.claimToken,
    required this.qrData,
    this.expiresAt,
    this.pollInterval = const Duration(milliseconds: 1500),
  });

  final String ticket;
  final String claimToken;
  final String qrData;
  final DateTime? expiresAt;
  final Duration pollInterval;

  factory QrLoginTicket.fromJson(Map<String, dynamic> json) {
    final rawInterval = asInt(json['pollIntervalMillis']) ?? 1500;
    return QrLoginTicket(
      ticket: asNonEmptyString(json['ticket']),
      claimToken: asNonEmptyString(json['claimToken']),
      qrData: asNonEmptyString(json['qrData']),
      expiresAt: DateTime.tryParse(asString(json['expiresAt']) ?? ''),
      pollInterval: Duration(milliseconds: rawInterval < 500 ? 500 : rawInterval),
    );
  }
}

/// Resultado de consultar un ticket QR. Cuando el estado es `confirmed`
/// incluye la sesión que debe adoptar el dispositivo que mostraba el QR.
class QrLoginPollResponse<T> {
  const QrLoginPollResponse({
    required this.status,
    this.session,
    this.expiresAt,
  });

  final QrLoginStatus status;
  final T? session;
  final DateTime? expiresAt;

  bool get isConfirmed =>
      status == QrLoginStatus.confirmed && session != null;
}

/// Resultado de validar el contenido escaneado de un QR.
class QrLoginPayload {
  const QrLoginPayload._({required this.raw, this.code, this.error});

  /// Texto normalizado que se envía al endpoint de autorización.
  final String raw;

  /// Código de aprobación extraído, útil para diagnósticos y pruebas.
  final String? code;

  /// Mensaje legible cuando el QR no es válido para la sección esperada.
  final String? error;

  bool get isValid => error == null;

  static final RegExp _rawCode = RegExp(r'^[0-9a-fA-F]{64}$');

  static QrLoginPayload validate(
    String input, {
    required QrLoginKind expectedKind,
  }) {
    final raw = input.trim();
    if (raw.isEmpty) {
      return const QrLoginPayload._(
        raw: '',
        error: 'El código QR está vacío.',
      );
    }

    if (_rawCode.hasMatch(raw)) {
      return QrLoginPayload._(raw: raw, code: raw.toLowerCase());
    }

    final uri = Uri.tryParse(raw);
    final scheme = uri?.scheme.toLowerCase();
    final host = uri?.host.toLowerCase();
    if (uri == null || scheme != 'animedb' || host != 'auth') {
      return const QrLoginPayload._(
        raw: '',
        error: 'Este código QR no pertenece a AnimeDB o está dañado.',
      );
    }
    if (uri.path != '/qr') {
      return const QrLoginPayload._(
        raw: '',
        error: 'Este código QR no pertenece a AnimeDB o está dañado.',
      );
    }

    final kind = QrLoginKind.fromWire(uri.queryParameters['type']);
    final code = uri.queryParameters['code'];
    if (kind == null || code == null || !_rawCode.hasMatch(code)) {
      return const QrLoginPayload._(
        raw: '',
        error: 'Este código QR no pertenece a AnimeDB o está dañado.',
      );
    }
    if (kind != expectedKind) {
      return QrLoginPayload._(
        raw: '',
        error: expectedKind == QrLoginKind.account
            ? 'Este código QR es para el acceso de administración. Ábrelo desde la pestaña Administración.'
            : 'Este código QR es para una cuenta de usuario. Ábrelo desde la pestaña Cuenta.',
      );
    }

    return QrLoginPayload._(raw: raw, code: code.toLowerCase());
  }
}
