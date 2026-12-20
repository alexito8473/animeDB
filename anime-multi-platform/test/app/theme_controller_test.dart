import 'package:anime_multi_platform/app/theme/theme_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('por defecto usa el tema del sistema', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final controller = ThemeController(preferences);

    expect(controller.mode, ThemeMode.system);
  });

  test('lee el tema guardado', () async {
    SharedPreferences.setMockInitialValues({
      ThemeController.storageKey: 'dark',
    });
    final preferences = await SharedPreferences.getInstance();
    final controller = ThemeController(preferences);

    expect(controller.mode, ThemeMode.dark);
  });

  test('guarda el tema y notifica el cambio', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final controller = ThemeController(preferences);
    var notified = 0;
    controller.addListener(() => notified++);

    await controller.setMode(ThemeMode.light);

    expect(controller.mode, ThemeMode.light);
    expect(preferences.getString(ThemeController.storageKey), 'light');
    expect(notified, 1);
  });

  test('no notifica si el tema es el mismo', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final controller = ThemeController(preferences);
    var notified = 0;
    controller.addListener(() => notified++);

    await controller.setMode(ThemeMode.system);

    expect(notified, 0);
  });
}
