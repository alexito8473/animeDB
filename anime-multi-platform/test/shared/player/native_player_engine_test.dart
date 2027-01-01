// ignore_for_file: non_constant_identifier_names

import 'dart:async';

import 'package:anime_multi_platform/shared/player/data/display_mode_service.dart';
import 'package:anime_multi_platform/shared/player/data/native_android_player_engine.dart';
import 'package:anime_multi_platform/shared/player/data/pigeon/native_player.g.dart';
import 'package:anime_multi_platform/shared/player/models/player_media.dart';
import 'package:anime_multi_platform/shared/player/models/player_settings.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeNativePlayerHostApi implements NativePlayerHostApi {
  @override
  BinaryMessenger? get pigeonVar_binaryMessenger => null;

  @override
  String get pigeonVar_messageChannelSuffix => '';

  NativePlayerOpenRequest? lastOpen;
  final List<NativePlayerOpenRequest> openRequests = [];
  double? lastVolume;
  double? lastRate;
  String? lastAudioTrack;
  String? lastSubtitleTrack;
  bool released = false;
  int playCalls = 0;
  int textureId = 1;
  int createTextureCalls = 0;
  PlatformException? openError;
  NativePlayerStats stats = NativePlayerStats(
    width: 0,
    height: 0,
    bufferedPercent: 0,
    decoder: 'MediaCodec (sistema)',
    renderer: 'SurfaceView',
  );

  @override
  Future<void> open(NativePlayerOpenRequest request) async {
    lastOpen = request;
    openRequests.add(request);
    final error = openError;
    if (error != null) {
      throw error;
    }
  }

  @override
  Future<void> play() async {
    playCalls += 1;
  }

  @override
  Future<void> pause() async {}

  @override
  Future<void> seekTo(int positionMs) async {}

  @override
  Future<void> setVolume(double volume) async {
    lastVolume = volume;
  }

  @override
  Future<void> setRate(double rate) async {
    lastRate = rate;
  }

  @override
  Future<void> selectAudioTrack(String id) async {
    lastAudioTrack = id;
  }

  @override
  Future<void> selectSubtitleTrack(String? id) async {
    lastSubtitleTrack = id;
  }

  @override
  Future<NativePlayerStats> getStats() async => stats;

  @override
  Future<List<NativeVideoDecoderInfo>> listVideoDecoders() async => const [];

  @override
  Future<void> clearFailedVideoDecoders() async {}

  @override
  Future<int> createVideoTexture() async {
    createTextureCalls += 1;
    return textureId;
  }

  @override
  Future<void> releaseVideoTexture() async {}

  @override
  Future<void> release() async {
    released = true;
  }
}

class _FakeDisplayModeHostApi implements DisplayModeHostApi {
  @override
  BinaryMessenger? get pigeonVar_binaryMessenger => null;

  @override
  String get pigeonVar_messageChannelSuffix => '';

  List<NativeDisplayMode> modes = const [];
  int? lastAppliedId;

  @override
  Future<List<NativeDisplayMode>> supportedModes() async => modes;

  @override
  Future<bool> setMode(int id) async {
    lastAppliedId = id;
    return true;
  }

  @override
  Future<void> restoreMode() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  DisplayModeService displayModeService({
    _FakeDisplayModeHostApi? api,
    bool supported = false,
  }) => DisplayModeService(
    api: api ?? _FakeDisplayModeHostApi(),
    supportedOverride: supported,
  );

  test('envía el contrato tipado a Android', () async {
    final host = _FakeNativePlayerHostApi();
    final events = StreamController<NativePlayerEvent>.broadcast();
    final engine = NativeAndroidPlayerEngine(
      const PlayerSettings(
        matchDisplayMode: false,
        androidDecoder: 'c2.mtk.avc.decoder',
      ),
      hostApi: host,
      displayModeService: displayModeService(),
      events: events.stream,
    );
    addTearDown(() async {
      await engine.dispose();
      await events.close();
    });

    await engine.open(
      Uri.parse('http://192.168.18.121:4000/media/s01e01.mp4'),
      startAt: const Duration(minutes: 2),
    );

    expect(host.lastOpen, isNotNull);
    expect(host.lastOpen!.url, 'http://192.168.18.121:4000/media/s01e01.mp4');
    expect(host.lastOpen!.startAtMs, 120000);
    expect(host.lastOpen!.autoPlay, isTrue);
    expect(host.lastOpen!.matchDisplayMode, isFalse);
    expect(host.lastOpen!.prefer1080p, isTrue);
    expect(host.lastOpen!.engine, NativePlayerEngineType.exoPlayer);
    expect(host.lastOpen!.bufferSeconds, 30);
    expect(host.lastOpen!.output, NativeVideoOutput.nativeSurface);
    expect(host.lastOpen!.decoderName, 'c2.mtk.avc.decoder');
    expect(host.createTextureCalls, 0);
  });

  test('permite elegir MediaPlayer y un búfer mayor', () async {
    final host = _FakeNativePlayerHostApi();
    final engine = NativeAndroidPlayerEngine(
      const PlayerSettings(
        matchDisplayMode: false,
        androidEngine: AndroidPlayerEngine.mediaPlayer,
        bufferSeconds: 60,
      ),
      hostApi: host,
      displayModeService: displayModeService(),
      events: const Stream<NativePlayerEvent>.empty(),
    );
    addTearDown(engine.dispose);

    await engine.open(Uri.parse('http://localhost/video.mp4'));

    expect(host.lastOpen!.engine, NativePlayerEngineType.mediaPlayer);
    expect(host.lastOpen!.bufferSeconds, 60);
    expect(host.lastOpen!.autoPlay, isTrue);
  });

  test('aplica el modo de pantalla antes del primer fotograma', () async {
    final host = _FakeNativePlayerHostApi();
    final displayHost = _FakeDisplayModeHostApi()
      ..modes = [
        NativeDisplayMode(id: 1, width: 1920, height: 1080, refreshRate: 60),
        NativeDisplayMode(id: 2, width: 1920, height: 1080, refreshRate: 24),
      ];
    final events = StreamController<NativePlayerEvent>.broadcast();
    final engine = NativeAndroidPlayerEngine(
      const PlayerSettings(),
      hostApi: host,
      displayModeService: displayModeService(api: displayHost, supported: true),
      events: events.stream,
    );
    addTearDown(() async {
      await engine.dispose();
      await events.close();
    });

    await engine.open(Uri.parse('http://localhost/video.mp4'));

    // Todavía no se reproduce: primero se ajusta la pantalla.
    expect(host.lastOpen!.autoPlay, isFalse);
    expect(host.playCalls, 0);

    events.add(
      NativePlayerEvent(
        type: NativePlayerEventType.prepared,
        durationMs: 1440000,
        width: 1920,
        height: 1080,
        buffering: false,
      ),
    );
    events.add(
      NativePlayerEvent(
        type: NativePlayerEventType.contentFps,
        contentFps: 23.976,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 500));

    expect(displayHost.lastAppliedId, 2);
    expect(host.playCalls, 1);
  });

  test('traduce los eventos nativos a los notificadores del motor', () async {
    final host = _FakeNativePlayerHostApi();
    final events = StreamController<NativePlayerEvent>.broadcast();
    final engine = NativeAndroidPlayerEngine(
      const PlayerSettings(),
      hostApi: host,
      displayModeService: displayModeService(),
      events: events.stream,
    );
    addTearDown(() async {
      await engine.dispose();
      await events.close();
    });

    await engine.open(Uri.parse('http://localhost/video.mp4'));

    events.add(
      NativePlayerEvent(
        type: NativePlayerEventType.prepared,
        durationMs: 1440000,
        width: 1920,
        height: 1080,
        buffering: false,
        contentFps: 23.976,
        tracks: NativePlayerTracks(
          audio: [
            NativePlayerTrack(
              id: '0',
              label: 'Japonés (Audio)',
              language: 'ja',
              selected: true,
            ),
          ],
          subtitle: [
            NativePlayerTrack(
              id: '2',
              label: 'Español (Subtítulo)',
              language: 'es',
              selected: false,
            ),
          ],
          selectedAudioTrackId: '0',
        ),
      ),
    );
    await pumpEventQueue();

    expect(engine.duration.value, const Duration(milliseconds: 1440000));
    expect(engine.videoSize.value?.width, 1920);
    expect(engine.videoSize.value?.height, 1080);
    expect(engine.buffering.value, isFalse);
    expect(engine.audioTracks.value, hasLength(1));
    expect(engine.audioTracks.value.single.language, 'ja');
    expect(engine.subtitleTracks.value, hasLength(1));
    expect(engine.subtitleTracks.value.single.type, PlayerTrackType.subtitle);
    expect(engine.selectedAudioTrackId.value, '0');

    events.add(
      NativePlayerEvent(
        type: NativePlayerEventType.position,
        positionMs: 65500,
        bufferedMs: 120000,
        playing: true,
      ),
    );
    await pumpEventQueue();

    expect(engine.position.value, const Duration(milliseconds: 65500));
    expect(engine.buffered.value, const Duration(milliseconds: 120000));
    expect(engine.playing.value, isTrue);

    events.add(
      NativePlayerEvent(type: NativePlayerEventType.completed, completed: true),
    );
    await pumpEventQueue();
    expect(engine.completed.value, isTrue);
    expect(engine.playing.value, isFalse);

    await engine.setVolume(40);
    expect(host.lastVolume, closeTo(0.4, 0.0001));
    await engine.setRate(1.5);
    expect(host.lastRate, 1.5);
    await engine.selectAudioTrack('0');
    expect(host.lastAudioTrack, '0');
    host.lastSubtitleTrack = '2';
    await engine.selectSubtitleTrack(null);
    expect(host.lastSubtitleTrack, isNull);
  });

  testWidgets('la textura 0 es válida y no usa el respaldo AndroidView', (
    tester,
  ) async {
    final host = _FakeNativePlayerHostApi()..textureId = 0;
    final engine = NativeAndroidPlayerEngine(
      const PlayerSettings(matchDisplayMode: false),
      hostApi: host,
      displayModeService: displayModeService(),
      events: const Stream<NativePlayerEvent>.empty(),
      videoOutput: NativeVideoOutput.flutterTexture,
    );
    addTearDown(engine.dispose);

    await engine.open(Uri.parse('http://localhost/video.mp4'));
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox(width: 1280, height: 720, child: engine.buildSurface()),
      ),
    );
    await tester.pump();

    expect(host.lastOpen!.output, NativeVideoOutput.flutterTexture);
    expect(find.byType(Texture), findsOneWidget);
    expect(find.byType(AndroidView), findsNothing);
  });

  testWidgets('usa SurfaceView nativo por defecto y cae a textura si falla', (
    tester,
  ) async {
    final host = _FakeNativePlayerHostApi()..textureId = 4;
    final events = StreamController<NativePlayerEvent>.broadcast();
    final engine = NativeAndroidPlayerEngine(
      const PlayerSettings(matchDisplayMode: false),
      hostApi: host,
      displayModeService: displayModeService(),
      events: events.stream,
    );
    addTearDown(() async {
      await engine.dispose();
      await events.close();
    });

    await engine.open(Uri.parse('http://localhost/video.mp4'));
    expect(host.lastOpen!.output, NativeVideoOutput.nativeSurface);
    expect(host.createTextureCalls, 0);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox(width: 1280, height: 720, child: engine.buildSurface()),
      ),
    );
    await tester.pump();
    expect(find.byType(AndroidView), findsOneWidget);

    events.add(
      NativePlayerEvent(
        type: NativePlayerEventType.info,
        message: 'SurfaceView sin superficie; usando textura Flutter',
        extra: -7002,
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(host.createTextureCalls, 1);
    expect(find.byType(Texture), findsOneWidget);
    expect(find.byType(AndroidView), findsNothing);
  });

  test('traduce las estadísticas del reproductor nativo', () async {
    final host = _FakeNativePlayerHostApi();
    final engine = NativeAndroidPlayerEngine(
      const PlayerSettings(),
      hostApi: host,
      displayModeService: displayModeService(),
      events: const Stream<NativePlayerEvent>.empty(),
    );
    addTearDown(engine.dispose);

    host.stats = NativePlayerStats(
      width: 1920,
      height: 1080,
      bufferedPercent: 42,
      decoder: 'MediaCodec (sistema)',
      renderer: 'SurfaceView',
      contentFps: 23.976,
      displayFps: 60,
      codec: 'AVC',
      droppedFrames: 3,
      decodedFrames: 1200,
      bufferSeconds: 28.5,
      bandwidthKbps: 18500,
    );

    final stats = await engine.readStats();

    expect(stats, isNotNull);
    expect(stats!.containerFps, 23.976);
    expect(stats.displayFps, 60);
    expect(stats.codec, 'AVC');
    expect(stats.droppedFrames, 3);
    expect(stats.decodedDroppedFrames, 1200);
    expect(stats.bufferedPercent, 42);
    expect(stats.cacheSeconds, 28.5);
    expect(stats.bandwidthKbps, 18500);
    expect(stats.videoSize?.width, 1920);
    expect(stats.renderer, 'SurfaceView');
  });

  test(
    'cambia a MediaPlayer si se agotan los decodificadores tras preparar',
    () async {
      final host = _FakeNativePlayerHostApi();
      final events = StreamController<NativePlayerEvent>.broadcast();
      final engine = NativeAndroidPlayerEngine(
        const PlayerSettings(matchDisplayMode: false),
        hostApi: host,
        displayModeService: displayModeService(),
        events: events.stream,
      );
      addTearDown(() async {
        await engine.dispose();
        await events.close();
      });

      await engine.open(Uri.parse('http://localhost/video.mp4'));
      events.add(
        NativePlayerEvent(
          type: NativePlayerEventType.prepared,
          durationMs: 1440000,
          width: 1920,
          height: 1080,
          buffering: false,
        ),
      );
      events.add(
        NativePlayerEvent(
          type: NativePlayerEventType.position,
          positionMs: 42000,
          bufferedMs: 90000,
          playing: true,
        ),
      );
      await pumpEventQueue();

      events.add(
        NativePlayerEvent(
          type: NativePlayerEventType.error,
          message: 'Ningún decodificador pudo mostrar imagen',
          extra: -7001,
        ),
      );
      await pumpEventQueue();

      expect(host.openRequests, hasLength(2));
      expect(host.openRequests.last.engine, NativePlayerEngineType.mediaPlayer);
      expect(host.openRequests.last.startAtMs, 42000);
      expect(host.openRequests.last.output, NativeVideoOutput.nativeSurface);
      expect(engine.error.value, isNull);
    },
  );

  test('muestra error si -7001 ocurre y el respaldo está desactivado', () async {
    final host = _FakeNativePlayerHostApi();
    final events = StreamController<NativePlayerEvent>.broadcast();
    final engine = NativeAndroidPlayerEngine(
      const PlayerSettings(matchDisplayMode: false),
      hostApi: host,
      displayModeService: displayModeService(),
      events: events.stream,
      enableFallbackEngine: false,
    );
    addTearDown(() async {
      await engine.dispose();
      await events.close();
    });

    await engine.open(Uri.parse('http://localhost/video.mp4'));
    events.add(
      NativePlayerEvent(
        type: NativePlayerEventType.error,
        message: 'Ningún decodificador pudo mostrar imagen',
        extra: -7001,
      ),
    );
    await pumpEventQueue();

    expect(host.openRequests, hasLength(1));
    expect(engine.error.value, contains('Ningún decodificador'));
    expect(engine.buffering.value, isFalse);
  });

  test('no cambia de motor ante un error normal después de preparar', () async {
    final host = _FakeNativePlayerHostApi();
    final events = StreamController<NativePlayerEvent>.broadcast();
    final engine = NativeAndroidPlayerEngine(
      const PlayerSettings(matchDisplayMode: false),
      hostApi: host,
      displayModeService: displayModeService(),
      events: events.stream,
    );
    addTearDown(() async {
      await engine.dispose();
      await events.close();
    });

    await engine.open(Uri.parse('http://localhost/video.mp4'));
    events.add(
      NativePlayerEvent(
        type: NativePlayerEventType.prepared,
        durationMs: 1440000,
        width: 1920,
        height: 1080,
        buffering: false,
      ),
    );
    await pumpEventQueue();

    events.add(
      NativePlayerEvent(
        type: NativePlayerEventType.error,
        message: 'Error de red',
        extra: 2001,
      ),
    );
    await pumpEventQueue();

    expect(host.openRequests, hasLength(1));
    expect(engine.error.value, contains('Error de red'));
  });

  test('convierte un PlatformException de apertura en error visible', () async {
    final host = _FakeNativePlayerHostApi()
      ..openError = PlatformException(
        code: 'error',
        message: 'No se pudo abrir el archivo',
      );
    final engine = NativeAndroidPlayerEngine(
      const PlayerSettings(),
      hostApi: host,
      displayModeService: displayModeService(),
      events: const Stream<NativePlayerEvent>.empty(),
    );
    addTearDown(engine.dispose);

    await engine.open(Uri.parse('http://localhost/roto.mp4'));

    expect(engine.error.value, contains('No se pudo abrir el archivo'));
    expect(engine.buffering.value, isFalse);
  });
}
