import 'package:anime_multi_platform/ui/domain/entities/media/media_detail.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/season.dart';
import 'package:equatable/equatable.dart';

enum MediaDetailStatus { initial, loading, success, failure }

class MediaDetailState extends Equatable {
  const MediaDetailState({
    this.status = MediaDetailStatus.initial,
    this.detail,
    this.season,
    this.selectedSeasonNumber,
    this.selectedEpisodeNumber,
    this.seasonLoading = false,
    this.error,
    this.seasonError,
  });

  static const Object _unset = Object();

  final MediaDetailStatus status;
  final MediaDetail? detail;
  final Season? season;
  final int? selectedSeasonNumber;
  final int? selectedEpisodeNumber;
  final bool seasonLoading;
  final String? error;
  final String? seasonError;

  MediaDetailState copyWith({
    MediaDetailStatus? status,
    Object? detail = _unset,
    Object? season = _unset,
    Object? selectedSeasonNumber = _unset,
    Object? selectedEpisodeNumber = _unset,
    bool? seasonLoading,
    Object? error = _unset,
    Object? seasonError = _unset,
  }) {
    return MediaDetailState(
      status: status ?? this.status,
      detail: identical(detail, _unset) ? this.detail : detail as MediaDetail?,
      season: identical(season, _unset) ? this.season : season as Season?,
      selectedSeasonNumber: identical(selectedSeasonNumber, _unset)
          ? this.selectedSeasonNumber
          : selectedSeasonNumber as int?,
      selectedEpisodeNumber: identical(selectedEpisodeNumber, _unset)
          ? this.selectedEpisodeNumber
          : selectedEpisodeNumber as int?,
      seasonLoading: seasonLoading ?? this.seasonLoading,
      error: identical(error, _unset) ? this.error : error as String?,
      seasonError: identical(seasonError, _unset)
          ? this.seasonError
          : seasonError as String?,
    );
  }

  @override
  List<Object?> get props => [
    status,
    detail,
    season,
    selectedSeasonNumber,
    selectedEpisodeNumber,
    seasonLoading,
    error,
    seasonError,
  ];
}
