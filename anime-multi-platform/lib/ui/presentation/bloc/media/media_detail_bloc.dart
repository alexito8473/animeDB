import 'package:anime_multi_platform/core/utils/error_messages.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_media_detail.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_season.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'media_detail_event.dart';
import 'media_detail_state.dart';

class MediaDetailBloc extends Bloc<MediaDetailEvent, MediaDetailState> {
  MediaDetailBloc({required this.getMediaDetail, required this.getSeason})
    : super(const MediaDetailState()) {
    on<MediaDetailStarted>(_onStarted);
    on<MediaDetailSeasonSelected>(_onSeasonSelected);
    on<MediaDetailRetry>(_onRetry);
    on<MediaDetailSeasonRetry>(_onSeasonRetry);
  }

  final GetMediaDetail getMediaDetail;
  final GetSeason getSeason;

  String? _slug;
  int? _requestedSeasonNumber;
  int? _requestedEpisodeNumber;
  int _requestToken = 0;

  Future<void> _onStarted(
    MediaDetailStarted event,
    Emitter<MediaDetailState> emit,
  ) async {
    _slug = event.slug;
    _requestedSeasonNumber = event.seasonNumber;
    _requestedEpisodeNumber = event.episodeNumber;
    final token = ++_requestToken;
    emit(const MediaDetailState(status: MediaDetailStatus.loading));

    try {
      final detail = await getMediaDetail(event.slug);
      if (token != _requestToken) {
        return;
      }

      int? initialSeasonNumber;
      if (event.seasonNumber != null) {
        for (final season in detail.seasons) {
          if (season.seasonNumber == event.seasonNumber) {
            initialSeasonNumber = season.seasonNumber;
            break;
          }
        }
      }
      initialSeasonNumber ??= detail.seasons.isEmpty
          ? null
          : detail.seasons.first.seasonNumber;
      final initialEpisodeNumber =
          event.seasonNumber == null ||
              initialSeasonNumber == event.seasonNumber
          ? event.episodeNumber
          : null;
      emit(
        MediaDetailState(
          status: MediaDetailStatus.success,
          detail: detail,
          selectedSeasonNumber: initialSeasonNumber,
          selectedEpisodeNumber: initialEpisodeNumber,
          seasonLoading: initialSeasonNumber != null,
        ),
      );

      if (initialSeasonNumber != null) {
        await _loadSeason(initialSeasonNumber, token, emit);
      }
    } catch (error) {
      if (token != _requestToken) {
        return;
      }
      emit(
        MediaDetailState(
          status: MediaDetailStatus.failure,
          error: messageFromError(error),
        ),
      );
    }
  }

  Future<void> _onSeasonSelected(
    MediaDetailSeasonSelected event,
    Emitter<MediaDetailState> emit,
  ) async {
    if (state.detail == null ||
        state.selectedSeasonNumber == event.seasonNumber) {
      return;
    }

    final token = ++_requestToken;
    emit(
      state.copyWith(
        selectedSeasonNumber: event.seasonNumber,
        selectedEpisodeNumber: null,
        seasonLoading: true,
        seasonError: null,
      ),
    );

    await _loadSeason(event.seasonNumber, token, emit);
  }

  Future<void> _onRetry(
    MediaDetailRetry event,
    Emitter<MediaDetailState> emit,
  ) async {
    final slug = _slug;
    if (slug == null) {
      return;
    }
    add(
      MediaDetailStarted(
        slug,
        seasonNumber: _requestedSeasonNumber,
        episodeNumber: _requestedEpisodeNumber,
      ),
    );
  }

  Future<void> _onSeasonRetry(
    MediaDetailSeasonRetry event,
    Emitter<MediaDetailState> emit,
  ) async {
    final seasonNumber = state.selectedSeasonNumber;
    if (seasonNumber == null) {
      return;
    }

    final token = ++_requestToken;
    emit(state.copyWith(seasonLoading: true, seasonError: null));
    await _loadSeason(seasonNumber, token, emit);
  }

  Future<void> _loadSeason(
    int seasonNumber,
    int token,
    Emitter<MediaDetailState> emit,
  ) async {
    final slug = _slug;
    if (slug == null) {
      return;
    }

    try {
      final season = await getSeason(slug, seasonNumber);
      if (token != _requestToken) {
        return;
      }
      emit(
        state.copyWith(
          season: season,
          selectedSeasonNumber: seasonNumber,
          seasonLoading: false,
          seasonError: null,
        ),
      );
    } catch (error) {
      if (token != _requestToken) {
        return;
      }
      emit(
        state.copyWith(
          seasonLoading: false,
          seasonError: messageFromError(error),
        ),
      );
    }
  }
}
