import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/core/network/api_exception.dart';
import 'package:anime_multi_platform/ui/data/models/qr/qr_login_models.dart';
import 'package:anime_multi_platform/ui/presentation/widgets/qr/qr_login_scanner_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final code = List.filled(64, 'e').join();
  final accountQr = 'animedb://auth/qr?type=account&code=$code';
  final adminQr = 'animedb://auth/qr?type=admin&code=$code';

  Widget buildScanner({
    required QrLoginKind kind,
    required Future<void> Function(String qrData) approve,
    required void Function(ValueChanged<String> detect) onReady,
    String? sample,
  }) {
    return MaterialApp(
      theme: AppTheme.dark(),
      home: QrLoginScannerScreen(
        kind: kind,
        approve: approve,
        returnLocation: kind == QrLoginKind.account ? '/account' : '/admin',
        scannerBuilder: (context, detect) {
          onReady(detect);
          return Center(
            child: ElevatedButton(
              onPressed: () => detect(sample ?? accountQr),
              child: const Text('Simular escaneo'),
            ),
          );
        },
      ),
    );
  }

  testWidgets('confirma antes de autorizar y adopta el flujo de cuenta', (
    tester,
  ) async {
    final approved = <String>[];
    late ValueChanged<String> detect;

    await tester.pumpWidget(
      buildScanner(
        kind: QrLoginKind.account,
        approve: (qr) async => approved.add(qr),
        onReady: (callback) => detect = callback,
      ),
    );
    detect(accountQr);
    await tester.pumpAndSettle();

    expect(find.text('¿Autorizar inicio de sesión?'), findsOneWidget);
    expect(approved, isEmpty);

    await tester.tap(find.widgetWithText(FilledButton, 'Autorizar'));
    await tester.pumpAndSettle();

    expect(approved, [accountQr]);
    expect(find.text('Inicio de sesión autorizado'), findsOneWidget);
  });

  testWidgets('cancelar la confirmación no autoriza el código', (tester) async {
    final approved = <String>[];
    late ValueChanged<String> detect;

    await tester.pumpWidget(
      buildScanner(
        kind: QrLoginKind.account,
        approve: (qr) async => approved.add(qr),
        onReady: (callback) => detect = callback,
      ),
    );
    detect(accountQr);
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(TextButton, 'Cancelar'));
    await tester.pumpAndSettle();
    expect(find.text('¿Autorizar inicio de sesión?'), findsNothing);
    expect(approved, isEmpty);

    detect(accountQr);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Autorizar'));
    await tester.pumpAndSettle();

    expect(approved, [accountQr]);
  });

  testWidgets('rechaza un QR de administración en el escáner de cuenta', (
    tester,
  ) async {
    late ValueChanged<String> detect;

    await tester.pumpWidget(
      buildScanner(
        kind: QrLoginKind.account,
        approve: (_) async {},
        onReady: (callback) => detect = callback,
      ),
    );
    detect(adminQr);
    await tester.pump();

    expect(
      find.textContaining('es para el acceso de administración'),
      findsOneWidget,
    );
    expect(find.text('¿Autorizar inicio de sesión?'), findsNothing);
    expect(find.text('Inicio de sesión autorizado'), findsNothing);
  });

  testWidgets('rechaza un QR dañado o ajeno a AnimeDB', (tester) async {
    late ValueChanged<String> detect;

    await tester.pumpWidget(
      buildScanner(
        kind: QrLoginKind.account,
        approve: (_) async {},
        onReady: (callback) => detect = callback,
      ),
    );
    detect('https://example.com/no-es-un-qr');
    await tester.pump();

    expect(find.textContaining('no pertenece a AnimeDB'), findsOneWidget);
    expect(find.text('¿Autorizar inicio de sesión?'), findsNothing);
  });

  testWidgets('muestra el error del backend al autorizar y permite reintentar', (
    tester,
  ) async {
    var attempts = 0;
    late ValueChanged<String> detect;

    await tester.pumpWidget(
      buildScanner(
        kind: QrLoginKind.admin,
        approve: (_) async {
          attempts += 1;
          if (attempts == 1) {
            throw const ApiException('El código QR ha caducado.');
          }
        },
        onReady: (callback) => detect = callback,
      ),
    );

    detect(adminQr);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('sesión de administración'),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Autorizar'));
    await tester.pumpAndSettle();

    expect(attempts, 1);
    expect(find.text('El código QR ha caducado.'), findsOneWidget);
    expect(find.text('Acceso de administración autorizado'), findsNothing);

    detect(adminQr);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Autorizar'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.text('Acceso de administración autorizado'), findsOneWidget);
  });
}
