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
  int _requestToken = 0;

  Future<void> _onStarted(
    MediaDetailStarted event,
    Emitter<MediaDetailState> emit,
  ) async {
    _slug = event.slug;
    final token = ++_requestToken;
    emit(const MediaDetailState(status: MediaDetailStatus.loading));

    try {
      final detail = await getMediaDetail(event.slug);
      if (token != _requestToken) {
        return;
      }

      final firstSeason = detail.seasons.isEmpty ? null : detail.seasons.first;
      emit(
        MediaDetailState(
          status: MediaDetailStatus.success,
          detail: detail,
          selectedSeasonNumber: firstSeason?.seasonNumber,
          seasonLoading: firstSeason != null,
        ),
      );

      if (firstSeason != null) {
        await _loadSeason(firstSeason.seasonNumber, token, emit);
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
    add(MediaDetailStarted(slug));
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
