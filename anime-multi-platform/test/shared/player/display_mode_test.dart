import 'package:anime_multi_platform/shared/player/models/display_mode.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const modes = <DisplayModeOption>[
    DisplayModeOption(id: 1, width: 3840, height: 2160, refreshRate: 60),
    DisplayModeOption(id: 2, width: 3840, height: 2160, refreshRate: 23.976),
    DisplayModeOption(id: 3, width: 1920, height: 1080, refreshRate: 23.976),
    DisplayModeOption(id: 4, width: 1920, height: 1080, refreshRate: 50),
    DisplayModeOption(id: 5, width: 1920, height: 1080, refreshRate: 60),
    DisplayModeOption(id: 6, width: 1280, height: 720, refreshRate: 50),
  ];

  test('elige 23,976 Hz y 1080p para anime a 23,976 fps', () {
    final selected = DisplayModeSelector.select(
      modes: modes,
      contentFps: 23.976,
      videoWidth: 1920,
      videoHeight: 1080,
      prefer1080p: true,
    );

    expect(selected?.width, 1920);
    expect(selected?.refreshRate, closeTo(23.976, 0.001));
  });

  test('elige 50 Hz para contenido a 25 fps', () {
    final selected = DisplayModeSelector.select(
      modes: modes,
      contentFps: 25,
      videoWidth: 1920,
      videoHeight: 1080,
    );

    expect(selected?.refreshRate, 50);
    expect(selected?.height, 1080);
  });

  test('sin preferencia de 1080p prioriza la frecuencia del contenido', () {
    final selected = DisplayModeSelector.select(
      modes: modes,
      contentFps: 23.976,
      videoWidth: 3840,
      videoHeight: 2160,
      prefer1080p: false,
    );

    expect(selected?.width, 3840);
    expect(selected?.refreshRate, closeTo(23.976, 0.001));
  });

  test('usa la frecuencia más cercana si no existe la exacta', () {
    const only60 = <DisplayModeOption>[
      DisplayModeOption(id: 10, width: 1920, height: 1080, refreshRate: 60),
    ];
    final selected = DisplayModeSelector.select(
      modes: only60,
      contentFps: 23.976,
      videoWidth: 1920,
      videoHeight: 1080,
    );

    expect(selected?.refreshRate, 60);
  });

  test('devuelve null si no hay modos', () {
    final selected = DisplayModeSelector.select(
      modes: const [],
      contentFps: 24,
      videoWidth: 1920,
      videoHeight: 1080,
    );
    expect(selected, isNull);
  });
}
