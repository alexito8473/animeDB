import 'package:anime_multi_platform/app/input/input_mode_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  test('en Android el modo mando es el valor por defecto', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final controller = InputModeController(preferences);

    expect(controller.mode, InputMode.remote);
    expect(controller.isRemote, isTrue);
  });

  test('en escritorio el modo escritura es el valor por defecto', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final controller = InputModeController(preferences);

    expect(controller.mode, InputMode.typing);
    expect(controller.isTyping, isTrue);
  });

  test('guarda y recupera la preferencia', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final controller = InputModeController(preferences);

    await controller.setMode(InputMode.typing);
    expect(controller.mode, InputMode.typing);
    expect(preferences.getString(InputModeController.storageKey), 'typing');

    final restored = InputModeController(preferences);
    expect(restored.mode, InputMode.typing);
  });

  test('un valor desconocido vuelve al valor por defecto', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    SharedPreferences.setMockInitialValues({
      InputModeController.storageKey: 'voz',
    });
    final preferences = await SharedPreferences.getInstance();
    final controller = InputModeController(preferences);

    expect(controller.mode, InputMode.remote);
  });
}
