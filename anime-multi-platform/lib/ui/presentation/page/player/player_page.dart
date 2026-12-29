import 'package:anime_multi_platform/ui/domain/usecases/player/build_episode_playback.dart';
import 'package:anime_multi_platform/ui/domain/usecases/player/build_movie_playback.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/player/player_bloc.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/player/player_event.dart';
import 'package:anime_multi_platform/ui/presentation/screen/player/player_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

class PlayerPage extends StatelessWidget {
  const PlayerPage({
    super.key,
    required this.slug,
    this.seasonNumber,
    this.episodeNumber,
    this.startAtSeconds,
  });

  final String slug;
  final int? seasonNumber;
  final int? episodeNumber;
  final int? startAtSeconds;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => PlayerBloc(
        slug: slug,
        seasonNumber: seasonNumber,
        episodeNumber: episodeNumber,
        startAtSeconds: startAtSeconds,
        buildMoviePlayback: context.read<BuildMoviePlayback>(),
        buildEpisodePlayback: context.read<BuildEpisodePlayback>(),
      )..add(const PlayerStarted()),
      child: const PlayerScreen(),
    );
  }
}
