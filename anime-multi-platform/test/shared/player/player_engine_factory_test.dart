import 'package:anime_multi_platform/shared/player/data/native_android_player_engine.dart';
import 'package:anime_multi_platform/shared/player/data/pigeon/native_player.g.dart';
import 'package:anime_multi_platform/shared/player/data/player_engine_factory.dart';
import 'package:anime_multi_platform/shared/player/models/player_settings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  test('crea ExoPlayer con el búfer y el decodificador elegidos', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final engine = createPlayerEngine(
      const PlayerSettings(
        bufferSeconds: 60,
        androidDecoder: 'c2.mtk.avc.decoder',
      ),
    );
    addTearDown(engine.dispose);

    expect(engine, isA<NativeAndroidPlayerEngine>());
    final native = engine as NativeAndroidPlayerEngine;
    expect(native.preferredEngine, NativePlayerEngineType.exoPlayer);
    expect(native.enableFallbackEngine, isTrue);
    expect(native.bufferSeconds, 60);
    expect(native.settings.androidDecoder, 'c2.mtk.avc.decoder');
  });

  test('crea MediaPlayer sin respaldo silencioso a ExoPlayer', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final engine = createPlayerEngine(
      const PlayerSettings(
        androidEngine: AndroidPlayerEngine.mediaPlayer,
        bufferSeconds: 15,
      ),
    );
    addTearDown(engine.dispose);

    final native = engine as NativeAndroidPlayerEngine;
    expect(native.preferredEngine, NativePlayerEngineType.mediaPlayer);
    expect(native.enableFallbackEngine, isFalse);
    expect(native.bufferSeconds, 15);
  });
}
