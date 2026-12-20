import 'package:anime_multi_platform/app/input/input_mode_controller.dart';
import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/widgets/remote_aware_text_field.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<InputModeController> createController(InputMode mode) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final controller = InputModeController(preferences);
    await controller.setMode(mode);
    return controller;
  }

  Widget wrap(InputModeController controller, Widget child) {
    return ChangeNotifierProvider<InputModeController>.value(
      value: controller,
      child: MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(body: child),
      ),
    );
  }

  testWidgets('en modo mando no hay TextField y se abre el teclado', (
    tester,
  ) async {
    final controller = await createController(InputMode.remote);
    final text = TextEditingController();
    addTearDown(text.dispose);
    var changed = '';

    await tester.pumpWidget(
      wrap(
        controller,
        RemoteAwareTextField(
          controller: text,
          keyboardTitle: 'Dirección',
          onChanged: (value) => changed = value,
          decoration: const InputDecoration(
            labelText: 'URL',
            hintText: 'http://localhost:4000',
          ),
        ),
      ),
    );

    expect(find.byType(TextField), findsNothing);
    expect(find.text('http://localhost:4000'), findsOneWidget);

    await tester.tap(find.text('http://localhost:4000'));
    await tester.pumpAndSettle();
    expect(find.text('Dirección'), findsOneWidget);

    await tester.tap(find.text('A'));
    await tester.pump();
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();

    expect(text.text, 'A');
    expect(changed, 'A');
  });

  testWidgets('en modo escritura se conserva el TextField', (tester) async {
    final controller = await createController(InputMode.typing);
    final text = TextEditingController(text: 'hola');
    addTearDown(text.dispose);

    await tester.pumpWidget(
      wrap(
        controller,
        RemoteAwareTextField(
          controller: text,
          decoration: const InputDecoration(hintText: 'Buscar'),
        ),
      ),
    );

    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('hola'), findsOneWidget);
  });
}
