import 'package:anime_multi_platform/shared/player/data/player_preferences.dart';
import 'package:anime_multi_platform/shared/player/models/player_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('valores por defecto del reproductor', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final player = PlayerPreferences(preferences);

    expect(player.matchDisplayMode, isTrue);
    expect(player.prefer1080p, isTrue);
    expect(player.autoPlayNext, isTrue);
    expect(player.showStats, isFalse);
    expect(player.bufferMb, 64);
    expect(player.bufferSeconds, 30);
    expect(player.androidEngine, AndroidPlayerEngine.exoPlayer);
    expect(player.androidDecoder, isNull);
    expect(player.subtitleScale, 1);
  });

  test('normaliza el búfer a 32, 64 o 128 MiB', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final player = PlayerPreferences(preferences);

    await player.setBufferMb(1);
    expect(player.bufferMb, 32);

    await player.setBufferMb(80);
    expect(player.bufferMb, 128);

    await player.setBufferMb(40);
    expect(player.bufferMb, 64);
  });

  test('normaliza el búfer de red y persiste el motor', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final player = PlayerPreferences(preferences);

    await player.setBufferSeconds(1);
    expect(player.bufferSeconds, 15);

    await player.setBufferSeconds(40);
    expect(player.bufferSeconds, 60);

    await player.setBufferSeconds(20);
    expect(player.bufferSeconds, 30);

    await player.setAndroidEngine(AndroidPlayerEngine.mediaPlayer);
    expect(player.androidEngine, AndroidPlayerEngine.mediaPlayer);
    expect(player.snapshot.androidEngine, AndroidPlayerEngine.mediaPlayer);

    await player.setAndroidEngine(AndroidPlayerEngine.exoPlayer);
    expect(player.androidEngine, AndroidPlayerEngine.exoPlayer);
    expect(player.snapshot.androidEngine, AndroidPlayerEngine.exoPlayer);

    await player.setAndroidDecoder('c2.mtk.avc.decoder');
    expect(player.androidDecoder, 'c2.mtk.avc.decoder');
    expect(player.snapshot.androidDecoder, 'c2.mtk.avc.decoder');

    await player.setAndroidDecoder('');
    expect(player.androidDecoder, isNull);
    expect(player.snapshot.androidDecoder, isNull);
  });

  test('normaliza la escala de subtítulos', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final player = PlayerPreferences(preferences);

    await player.setSubtitleScale(1.22);
    expect(player.subtitleScale, 1.15);

    await player.setSubtitleScale(1.4);
    expect(player.subtitleScale, 1.3);
  });

  test('persiste los interruptores', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final player = PlayerPreferences(preferences);
    var notified = 0;
    player.addListener(() => notified++);

    await player.setMatchDisplayMode(false);
    await player.setPrefer1080p(false);
    await player.setAutoPlayNext(false);
    await player.setShowStats(true);

    expect(player.matchDisplayMode, isFalse);
    expect(player.prefer1080p, isFalse);
    expect(player.autoPlayNext, isFalse);
    expect(player.showStats, isTrue);
    expect(notified, 4);
    expect(player.snapshot.showStats, isTrue);
  });
}
