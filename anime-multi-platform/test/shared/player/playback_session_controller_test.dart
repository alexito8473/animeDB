import 'dart:async';

import 'package:anime_multi_platform/core/storage/playback_progress_store.dart';
import 'package:anime_multi_platform/shared/player/data/player_engine.dart';
import 'package:anime_multi_platform/shared/player/models/player_media.dart';
import 'package:anime_multi_platform/shared/player/models/player_settings.dart';
import 'package:anime_multi_platform/shared/player/presentation/playback_session.dart';
import 'package:anime_multi_platform/ui/domain/entities/player/playback_request.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePlayerEngine extends PlayerEngine {
  _FakePlayerEngine({
    Duration position = Duration.zero,
    Duration duration = Duration.zero,
  }) : super(const PlayerSettings()) {
    this.position.value = position;
    this.duration.value = duration;
  }

  @override
  final ValueNotifier<Duration> position = ValueNotifier(Duration.zero);
  @override
  final ValueNotifier<Duration> duration = ValueNotifier(Duration.zero);
  @override
  final ValueNotifier<Duration> buffered = ValueNotifier(Duration.zero);
  @override
  final ValueNotifier<bool> playing = ValueNotifier(false);
  @override
  final ValueNotifier<bool> buffering = ValueNotifier(false);
  @override
  final ValueNotifier<bool> completed = ValueNotifier(false);
  @override
  final ValueNotifier<String?> error = ValueNotifier(null);
  @override
  final ValueNotifier<PlayerVideoSize?> videoSize = ValueNotifier(null);
  @override
  final ValueNotifier<List<PlayerTrack>> audioTracks = ValueNotifier(const []);
  @override
  final ValueNotifier<List<PlayerTrack>> subtitleTracks = ValueNotifier(
    const [],
  );
  @override
  final ValueNotifier<String?> selectedAudioTrackId = ValueNotifier(null);
  @override
  final ValueNotifier<String?> selectedSubtitleTrackId = ValueNotifier(null);

  int disposeCalls = 0;
  bool disposed = false;
  Completer<void>? disposeGate;

  @override
  Widget buildSurface() => const SizedBox.shrink();

  @override
  Future<void> dispose() async {
    disposeCalls++;
    disposed = true;
    final gate = disposeGate;
    if (gate != null) {
      await gate.future;
    }
  }

  @override
  Future<void> open(Uri url, {Duration? startAt}) async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> togglePlay() async {}

  @override
  Future<void> seek(Duration target) async {}

  @override
  Future<void> seekBy(Duration delta) async {}

  @override
  Future<void> setVolume(double value) async {}

  @override
  Future<void> setRate(double value) async {}

  @override
  Future<void> selectAudioTrack(String id) async {}

  @override
  Future<void> selectSubtitleTrack(String? id) async {}

  @override
  Future<PlayerStats?> readStats() async => null;
}

const PlaybackRequest _request = PlaybackRequest(
  title: 'Película de prueba',
  sources: [],
  resumeKey: 'movie:1',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences preferences;
  late PlaybackProgressStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    store = PlaybackProgressStore(preferences);
  });

  test('close libera el motor antes de persistir el progreso', () async {
    final engine = _FakePlayerEngine(
      position: const Duration(seconds: 42),
      duration: const Duration(seconds: 1200),
    );
    final gate = Completer<void>();
    engine.disposeGate = gate;
    final calls = <(Duration, Duration, bool, bool)>[];
    final controller = PlaybackSessionController(store);
    controller.handOff(
      PlaybackSession(
        engine: engine,
        request: _request,
        location: '/player/movie/1',
        onProgress: (position, duration, completed) async {
          calls.add((position, duration, completed, engine.disposed));
        },
      ),
    );

    final closing = controller.close();

    expect(controller.isActive, isFalse);
    expect(engine.disposeCalls, 1);
    await pumpEventQueue();
    expect(calls, isEmpty, reason: 'no persiste hasta terminar el cierre');

    gate.complete();
    await closing;

    expect(calls, [
      (const Duration(seconds: 42), const Duration(seconds: 1200), false, true),
    ]);
    expect(await store.read('movie:1'), const Duration(seconds: 42));
    controller.dispose();
  });

  test('handOff anterior libera su motor y persiste sin esperar', () async {
    final oldEngine = _FakePlayerEngine(
      position: const Duration(seconds: 30),
      duration: const Duration(seconds: 600),
    );
    oldEngine.disposeGate = Completer<void>();
    final newEngine = _FakePlayerEngine(
      position: const Duration(seconds: 10),
      duration: const Duration(seconds: 600),
    );
    var oldCompleted = false;
    final controller = PlaybackSessionController(store);

    controller.handOff(
      PlaybackSession(
        engine: oldEngine,
        request: const PlaybackRequest(
          title: 'Anterior',
          sources: [],
          resumeKey: 'movie:old',
        ),
        location: '/player/movie/old',
        onProgress: (position, duration, completed) async {
          oldCompleted = completed;
        },
      ),
    );
    controller.handOff(
      PlaybackSession(
        engine: newEngine,
        request: const PlaybackRequest(
          title: 'Nueva',
          sources: [],
          resumeKey: 'movie:new',
        ),
        location: '/player/movie/new',
      ),
    );

    expect(oldEngine.disposeCalls, 1);
    expect(oldEngine.disposed, isTrue);
    expect(newEngine.disposed, isFalse);
    expect(controller.isActive, isTrue);
    expect(controller.session?.engine, same(newEngine));

    await pumpEventQueue();
    expect(oldCompleted, isFalse);
    expect(await store.read('movie:old'), const Duration(seconds: 30));

    controller.show();
    expect(controller.isVisible, isTrue);
    controller.dispose();
    expect(newEngine.disposeCalls, 1);
    expect(newEngine.disposed, isTrue);
    expect(oldEngine.disposeCalls, 1);
    oldEngine.disposeGate!.complete();
  });

  test('close al terminar limpia el progreso local', () async {
    await store.save('movie:1', const Duration(seconds: 300));
    final engine = _FakePlayerEngine(
      position: const Duration(seconds: 1190),
      duration: const Duration(seconds: 1200),
    );
    final calls = <(Duration, Duration, bool)>[];
    final controller = PlaybackSessionController(store);
    controller.handOff(
      PlaybackSession(
        engine: engine,
        request: _request,
        location: '/player/movie/1',
        onProgress: (position, duration, completed) async {
          calls.add((position, duration, completed));
        },
      ),
    );

    await controller.close();

    expect(engine.disposed, isTrue);
    expect(await store.read('movie:1'), isNull);
    expect(calls, [
      (const Duration(seconds: 1190), const Duration(seconds: 1200), true),
    ]);
    controller.dispose();
  });

  test('closeIfNot solo cierra sesiones de otro contenido', () async {
    final engine = _FakePlayerEngine(
      position: const Duration(seconds: 20),
      duration: const Duration(seconds: 600),
    );
    final controller = PlaybackSessionController(store);
    controller.handOff(
      PlaybackSession(
        engine: engine,
        request: _request,
        location: '/player/movie/1',
      ),
    );

    await controller.closeIfNot('movie:1');
    expect(engine.disposed, isFalse);
    expect(controller.isActive, isTrue);

    await controller.closeIfNot('episode:9');
    expect(engine.disposed, isTrue);
    expect(controller.isActive, isFalse);
    controller.dispose();
  });
}
