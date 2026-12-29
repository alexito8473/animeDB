import 'package:anime_multi_platform/ui/domain/entities/media/home_feed.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/media_summary.dart';
import 'package:equatable/equatable.dart';

enum HomeStatus { initial, loading, success, failure }

class HomeState extends Equatable {
  const HomeState({
    this.status = HomeStatus.initial,
    this.featured = const [],
    this.anime = const [],
    this.series = const [],
    this.movies = const [],
    this.feed = const HomeFeed.empty(),
    this.error,
  });

  final HomeStatus status;
  final List<MediaSummary> featured;
  final List<MediaSummary> anime;
  final List<MediaSummary> series;
  final List<MediaSummary> movies;
  final HomeFeed feed;
  final String? error;

  const HomeState.initial() : this();

  const HomeState.loading() : this(status: HomeStatus.loading);

  const HomeState.success({
    required List<MediaSummary> featured,
    required List<MediaSummary> series,
    required List<MediaSummary> movies,
    List<MediaSummary> anime = const [],
    HomeFeed feed = const HomeFeed.empty(),
  }) : this(
         status: HomeStatus.success,
         featured: featured,
         anime: anime,
         series: series,
         movies: movies,
         feed: feed,
       );

  const HomeState.failure(String message)
    : this(status: HomeStatus.failure, error: message);

  bool get hasContent =>
      featured.isNotEmpty ||
      anime.isNotEmpty ||
      series.isNotEmpty ||
      movies.isNotEmpty ||
      feed.hasContent;

  @override
  List<Object?> get props => [
    status,
    featured,
    anime,
    series,
    movies,
    feed,
    error,
  ];
}
