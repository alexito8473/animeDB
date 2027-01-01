import 'package:anime_multi_platform/ui/data/models/qr/qr_login_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final code = List.filled(64, 'a').join();

  group('QrLoginTicket', () {
    test('interpreta la respuesta de inicio y acota el intervalo', () {
      final ticket = QrLoginTicket.fromJson({
        'ticket': 't1',
        'claimToken': 'c1',
        'qrData': 'animedb://auth/qr?type=account&code=$code',
        'expiresAt': '2027-01-01T12:02:00Z',
        'pollIntervalMillis': 120,
      });

      expect(ticket.ticket, 't1');
      expect(ticket.claimToken, 'c1');
      expect(ticket.qrData, contains('type=account'));
      expect(ticket.expiresAt, DateTime.utc(2027, 1, 1, 12, 2));
      expect(ticket.pollInterval, const Duration(milliseconds: 500));
    });

    test('usa un intervalo por defecto si falta', () {
      final ticket = QrLoginTicket.fromJson({
        'ticket': 't1',
        'claimToken': 'c1',
        'qrData': 'qr',
      });

      expect(ticket.pollInterval, const Duration(milliseconds: 1500));
      expect(ticket.expiresAt, isNull);
    });
  });

  group('QrLoginPayload', () {
    test('acepta un payload de cuenta válido y extrae el código', () {
      final payload = QrLoginPayload.validate(
        '  animedb://auth/qr?type=account&code=${code.toUpperCase()}  ',
        expectedKind: QrLoginKind.account,
      );

      expect(payload.isValid, isTrue);
      expect(payload.code, code);
      expect(payload.raw, 'animedb://auth/qr?type=account&code=${code.toUpperCase()}');
    });

    test('acepta el código hexadecimal directo', () {
      final payload = QrLoginPayload.validate(
        code.toUpperCase(),
        expectedKind: QrLoginKind.admin,
      );

      expect(payload.isValid, isTrue);
      expect(payload.code, code);
    });

    test('rechaza un QR de administración en la sección de cuenta', () {
      final payload = QrLoginPayload.validate(
        'animedb://auth/qr?type=admin&code=$code',
        expectedKind: QrLoginKind.account,
      );

      expect(payload.isValid, isFalse);
      expect(payload.error, contains('administración'));
    });

    test('rechaza un QR de cuenta en la sección de administración', () {
      final payload = QrLoginPayload.validate(
        'animedb://auth/qr?type=account&code=$code',
        expectedKind: QrLoginKind.admin,
      );

      expect(payload.isValid, isFalse);
      expect(payload.error, contains('usuario'));
    });

    test('rechaza códigos vacíos, esquemas ajenos o códigos mal formados', () {
      for (final input in [
        '   ',
        'https://example.com/qr?code=$code',
        'animedb://other/qr?type=account&code=$code',
        'animedb://auth/qr?type=account&code=1234',
        'animedb://auth/qr?type=otro&code=$code',
      ]) {
        final payload = QrLoginPayload.validate(
          input,
          expectedKind: QrLoginKind.account,
        );
        expect(payload.isValid, isFalse, reason: input);
        expect(payload.error, isNotNull, reason: input);
      }
    });
  });
}
