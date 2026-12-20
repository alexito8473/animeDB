import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/widgets/on_screen_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> openKeyboard(
    WidgetTester tester, {
    required void Function(String?) onResult,
    String initialValue = '',
    bool urlMode = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Builder(
          builder: (context) {
            return Center(
              child: FilledButton(
                onPressed: () async {
                  final result = await showOnScreenKeyboard(
                    context,
                    title: 'Prueba',
                    initialValue: initialValue,
                    hintText: 'Escribe algo',
                    urlMode: urlMode,
                  );
                  onResult(result);
                },
                child: const Text('Abrir teclado'),
              ),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('Abrir teclado'));
    await tester.pumpAndSettle();
  }

  testWidgets('escribe letras, borra y acepta', (tester) async {
    String? result;
    await openKeyboard(
      tester,
      initialValue: 'http://',
      onResult: (value) => result = value,
    );

    expect(find.text('Prueba'), findsOneWidget);
    expect(find.text('http://'), findsOneWidget);

    await tester.tap(find.text('A'));
    await tester.pump();
    await tester.tap(find.text('B'));
    await tester.pump();
    expect(find.text('http://AB'), findsOneWidget);

    await tester.tap(find.text('Borrar'));
    await tester.pump();
    expect(find.text('http://A'), findsOneWidget);

    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();
    expect(result, 'http://A');
    expect(find.byType(OnScreenKeyboardDialog), findsNothing);
  });

  testWidgets('cambia a números y limpia el texto', (tester) async {
    String? result;
    await openKeyboard(
      tester,
      initialValue: 'abc',
      onResult: (value) => result = value,
    );

    await tester.tap(find.text('Números'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1'));
    await tester.pump();
    await tester.tap(find.text('2'));
    await tester.pump();
    expect(find.text('abc12'), findsOneWidget);

    await tester.tap(find.text('Limpiar'));
    await tester.pump();
    expect(find.text('Escribe algo'), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(result, isNull);
  });

  testWidgets('el modo URL ofrece atajos', (tester) async {
    String? result;
    await openKeyboard(
      tester,
      onResult: (value) => result = value,
      urlMode: true,
    );

    await tester.tap(find.text('https://'));
    await tester.pump();
    expect(find.text('https://'), findsNWidgets(2));

    await tester.ensureVisible(find.text('Aceptar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();
    expect(result, 'https://');
  });
}
