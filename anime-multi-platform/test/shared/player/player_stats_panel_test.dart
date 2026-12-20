import 'package:anime_multi_platform/shared/player/models/player_media.dart';
import 'package:anime_multi_platform/shared/player/presentation/player_controls.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('muestra un estado visible si aún no hay estadísticas', (
    tester,
  ) async {
    final stats = ValueNotifier<PlayerStats?>(null);
    addTearDown(stats.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Stack(children: [PlayerStatsPanel(stats: stats)]),
      ),
    );

    expect(find.text('Leyendo estadísticas…'), findsOneWidget);
    expect(find.textContaining('motor solicitado'), findsNothing);
  });

  testWidgets('muestra motor, decodificador y drops', (tester) async {
    final stats = ValueNotifier<PlayerStats?>(
      const PlayerStats(
        videoSize: PlayerVideoSize(1920, 1080),
        codec: 'avc1.640028',
        containerFps: 23.976,
        displayFps: 60,
        decoder: 'c2.mtk.avc.decoder',
        renderer: 'ExoPlayer · textura Flutter',
        requestedEngine: 'ExoPlayer',
        activeEngine: 'ExoPlayer',
        droppedFrames: 50,
      ),
    );
    addTearDown(stats.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Stack(children: [PlayerStatsPanel(stats: stats)]),
      ),
    );

    expect(find.textContaining('motor solicitado ExoPlayer'), findsOneWidget);
    expect(find.textContaining('c2.mtk.avc.decoder'), findsOneWidget);
    expect(find.textContaining('drop 50'), findsOneWidget);
  });
}
