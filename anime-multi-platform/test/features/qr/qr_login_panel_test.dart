import 'package:anime_multi_platform/core/network/api_exception.dart';
import 'package:anime_multi_platform/ui/data/models/account/account_models.dart';
import 'package:anime_multi_platform/ui/data/models/qr/qr_login_models.dart';
import 'package:anime_multi_platform/ui/presentation/widgets/qr/qr_login_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final code = List.filled(64, 'd').join();
  final qrData = 'animedb://auth/qr?type=account&code=$code';
  const session = AccountSession(
    id: 1,
    email: 'ana@example.com',
    name: 'Ana',
  );

  QrLoginTicket ticket({
    Duration ttl = const Duration(minutes: 2),
    Duration pollInterval = const Duration(milliseconds: 100),
  }) {
    return QrLoginTicket(
      ticket: 'ticket-1',
      claimToken: 'claim-1',
      qrData: qrData,
      expiresAt: DateTime.now().add(ttl),
      pollInterval: pollInterval,
    );
  }

  Widget wrap(Widget child) {
    return MaterialApp(home: Scaffold(body: child));
  }

  testWidgets('muestra el QR y adopta la sesión cuando el móvil lo confirma', (
    tester,
  ) async {
    final confirmed = <AccountSession>[];
    final current = ticket();

    await tester.pumpWidget(
      wrap(
        QrLoginPanel<AccountSession>(
          kind: QrLoginKind.account,
          rememberMe: true,
          start: () async => current,
          poll: (t) async => const QrLoginPollResponse<AccountSession>(
            status: QrLoginStatus.confirmed,
            session: session,
          ),
          onConfirmed: confirmed.add,
          onUsePassword: () {},
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const ValueKey('qr-login-image')), findsOneWidget);
    expect(find.textContaining('Caduca en'), findsOneWidget);
    expect(confirmed, isEmpty);

    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    expect(confirmed, hasLength(1));
    expect(confirmed.single.email, 'ana@example.com');
  });

  testWidgets('sigue pendiente hasta que el backend marca el QR caducado', (
    tester,
  ) async {
    var polls = 0;
    final current = ticket(pollInterval: const Duration(milliseconds: 50));

    await tester.pumpWidget(
      wrap(
        QrLoginPanel<AccountSession>(
          kind: QrLoginKind.account,
          rememberMe: true,
          start: () async => current,
          poll: (t) async {
            polls += 1;
            return QrLoginPollResponse<AccountSession>(
              status: polls == 1
                  ? QrLoginStatus.pending
                  : QrLoginStatus.expired,
            );
          },
          onConfirmed: (_) {},
          onUsePassword: () {},
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('qr-login-image')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();
    expect(polls, 1);
    expect(find.byKey(const ValueKey('qr-login-image')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();
    expect(polls, 2);
    expect(find.text('El código QR ha caducado.'), findsOneWidget);
    expect(find.text('Generar un código nuevo'), findsOneWidget);
  });

  testWidgets('un QR ya caducado no inicia el polling', (tester) async {
    var polls = 0;

    await tester.pumpWidget(
      wrap(
        QrLoginPanel<AccountSession>(
          kind: QrLoginKind.account,
          rememberMe: true,
          start: () async => ticket(ttl: const Duration(seconds: -5)),
          poll: (t) async {
            polls += 1;
            return const QrLoginPollResponse<AccountSession>(
              status: QrLoginStatus.pending,
            );
          },
          onConfirmed: (_) {},
          onUsePassword: () {},
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('El código QR ha caducado.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(polls, 0);
  });

  testWidgets('muestra el error de inicio y permite regenerar el código', (
    tester,
  ) async {
    var starts = 0;

    await tester.pumpWidget(
      wrap(
        QrLoginPanel<AccountSession>(
          kind: QrLoginKind.account,
          rememberMe: true,
          start: () async {
            starts += 1;
            if (starts == 1) {
              throw const ApiException('No hay conexión con el servidor.');
            }
            return ticket();
          },
          poll: (t) async => const QrLoginPollResponse<AccountSession>(
            status: QrLoginStatus.pending,
          ),
          onConfirmed: (_) {},
          onUsePassword: () {},
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('No hay conexión con el servidor.'), findsOneWidget);
    expect(find.byKey(const ValueKey('qr-login-image')), findsNothing);

    await tester.tap(find.text('Generar un código nuevo'));
    await tester.pump();
    await tester.pump();

    expect(starts, 2);
    expect(find.byKey(const ValueKey('qr-login-image')), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('vuelve al formulario de contraseña desde el panel QR', (
    tester,
  ) async {
    var usePassword = false;

    await tester.pumpWidget(
      wrap(
        QrLoginPanel<AccountSession>(
          kind: QrLoginKind.account,
          rememberMe: true,
          start: () async => ticket(ttl: const Duration(seconds: -1)),
          poll: (t) async => const QrLoginPollResponse<AccountSession>(
            status: QrLoginStatus.pending,
          ),
          onConfirmed: (_) {},
          onUsePassword: () => usePassword = true,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    await tester.tap(find.text('Usar correo y contraseña'));
    await tester.pump();

    expect(usePassword, isTrue);
  });
}
