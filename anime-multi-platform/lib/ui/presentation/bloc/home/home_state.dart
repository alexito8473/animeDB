import 'package:anime_multi_platform/ui/domain/entities/media/media_summary.dart';
import 'package:equatable/equatable.dart';

enum HomeStatus { initial, loading, success, failure }

class HomeState extends Equatable {
  const HomeState({
    this.status = HomeStatus.initial,
    this.featured = const [],
    this.series = const [],
    this.movies = const [],
    this.error,
  });

  final HomeStatus status;
  final List<MediaSummary> featured;
  final List<MediaSummary> series;
  final List<MediaSummary> movies;
  final String? error;

  const HomeState.initial() : this();

  const HomeState.loading() : this(status: HomeStatus.loading);

  const HomeState.success({
    required List<MediaSummary> featured,
    required List<MediaSummary> series,
    required List<MediaSummary> movies,
  }) : this(
         status: HomeStatus.success,
         featured: featured,
         series: series,
         movies: movies,
       );

  const HomeState.failure(String message)
    : this(status: HomeStatus.failure, error: message);

  bool get hasContent =>
      featured.isNotEmpty || series.isNotEmpty || movies.isNotEmpty;

  @override
  List<Object?> get props => [status, featured, series, movies, error];
}
