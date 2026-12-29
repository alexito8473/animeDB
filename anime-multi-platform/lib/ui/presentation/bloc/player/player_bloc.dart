import 'package:anime_multi_platform/core/utils/error_messages.dart';
import 'package:anime_multi_platform/ui/domain/usecases/player/build_episode_playback.dart';
import 'package:anime_multi_platform/ui/domain/usecases/player/build_movie_playback.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'player_event.dart';
import 'player_state.dart';

class PlayerBloc extends Bloc<PlayerEvent, PlayerState> {
  PlayerBloc({
    required this.slug,
    required this.buildMoviePlayback,
    required this.buildEpisodePlayback,
    this.seasonNumber,
    this.episodeNumber,
    this.startAtSeconds,
  }) : super(const PlayerState()) {
    on<PlayerStarted>(_onStarted);
    on<PlayerRetry>(_onStarted);
  }

  final String slug;
  final int? seasonNumber;
  final int? episodeNumber;
  final int? startAtSeconds;

  final BuildMoviePlayback buildMoviePlayback;
  final BuildEpisodePlayback buildEpisodePlayback;

  bool get isEpisode => seasonNumber != null && episodeNumber != null;

  Future<void> _onStarted(PlayerEvent event, Emitter<PlayerState> emit) async {
    emit(const PlayerState(status: PlayerStatus.loading));

    try {
      final request = isEpisode
          ? await buildEpisodePlayback(slug, seasonNumber!, episodeNumber!)
          : await buildMoviePlayback(slug);

      emit(
        PlayerState(
          status: PlayerStatus.ready,
          request: request,
          startAtSeconds: startAtSeconds,
        ),
      );
    } catch (error) {
      emit(
        PlayerState(
          status: PlayerStatus.failure,
          error: messageFromError(error),
        ),
      );
    }
  }
}
