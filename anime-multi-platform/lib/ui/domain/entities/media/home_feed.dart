import 'package:equatable/equatable.dart';

import 'media_summary.dart';

enum UpcomingReleaseType { episode, media }

class CatalogStats extends Equatable {
  const CatalogStats({
    required this.total,
    required this.anime,
    required this.series,
    required this.movies,
    required this.others,
  });

  const CatalogStats.empty()
    : total = 0,
      anime = 0,
      series = 0,
      movies = 0,
      others = 0;

  final int total;
  final int anime;
  final int series;
  final int movies;
  final int others;

  @override
  List<Object?> get props => [total, anime, series, movies, others];
}

class LatestSeason extends Equatable {
  const LatestSeason({
    required this.mediaId,
    required this.mediaSlug,
    required this.mediaTitle,
    required this.seasonNumber,
    required this.episodeCount,
    this.seasonTitle,
    this.posterUrl,
    this.backdropUrl,
    this.releaseYear,
  });

  final int mediaId;
  final String mediaSlug;
  final String mediaTitle;
  final int seasonNumber;
  final int episodeCount;
  final String? seasonTitle;
  final Uri? posterUrl;
  final Uri? backdropUrl;
  final int? releaseYear;

  String get displayTitle {
    final title = seasonTitle?.trim();
    if (title != null && title.isNotEmpty) {
      return title;
    }
    return 'Temporada $seasonNumber';
  }

  String get episodeCountLabel =>
      '$episodeCount ${episodeCount == 1 ? 'episodio' : 'episodios'}';

  @override
  List<Object?> get props => [
    mediaId,
    mediaSlug,
    mediaTitle,
    seasonNumber,
    episodeCount,
    seasonTitle,
    posterUrl,
    backdropUrl,
    releaseYear,
  ];
}

class LatestEpisode extends Equatable {
  const LatestEpisode({
    required this.mediaId,
    required this.mediaSlug,
    required this.mediaTitle,
    required this.seasonNumber,
    required this.episodeNumber,
    required this.title,
    required this.videoCount,
    this.thumbnailUrl,
    this.backdropUrl,
    this.posterUrl,
    this.durationSeconds,
    this.airDate,
  });

  final int mediaId;
  final String mediaSlug;
  final String mediaTitle;
  final int seasonNumber;
  final int episodeNumber;
  final String title;
  final int videoCount;
  final Uri? thumbnailUrl;
  final Uri? backdropUrl;
  final Uri? posterUrl;
  final int? durationSeconds;
  final DateTime? airDate;

  String get code => 'T$seasonNumber · E$episodeNumber';

  Uri? get imageUrl => thumbnailUrl ?? backdropUrl ?? posterUrl;

  @override
  List<Object?> get props => [
    mediaId,
    mediaSlug,
    mediaTitle,
    seasonNumber,
    episodeNumber,
    title,
    videoCount,
    thumbnailUrl,
    backdropUrl,
    posterUrl,
    durationSeconds,
    airDate,
  ];
}

class UpcomingRelease extends Equatable {
  const UpcomingRelease({
    required this.type,
    required this.mediaId,
    required this.mediaSlug,
    required this.mediaTitle,
    required this.title,
    this.seasonNumber,
    this.episodeNumber,
    this.imageUrl,
    this.backdropUrl,
    this.airDate,
    this.releaseYear,
  });

  final UpcomingReleaseType type;
  final int mediaId;
  final String mediaSlug;
  final String mediaTitle;
  final String title;
  final int? seasonNumber;
  final int? episodeNumber;
  final Uri? imageUrl;
  final Uri? backdropUrl;
  final DateTime? airDate;
  final int? releaseYear;

  bool get isEpisode => type == UpcomingReleaseType.episode;

  String get typeLabel => isEpisode ? 'Episodio' : 'Estreno';

  @override
  List<Object?> get props => [
    type,
    mediaId,
    mediaSlug,
    mediaTitle,
    title,
    seasonNumber,
    episodeNumber,
    imageUrl,
    backdropUrl,
    airDate,
    releaseYear,
  ];
}

class HomeFeed extends Equatable {
  const HomeFeed({
    this.recent = const [],
    this.latestSeasons = const [],
    this.latestEpisodes = const [],
    this.upcoming = const [],
    this.stats = const CatalogStats.empty(),
  });

  const HomeFeed.empty() : this();

  final List<MediaSummary> recent;
  final List<LatestSeason> latestSeasons;
  final List<LatestEpisode> latestEpisodes;
  final List<UpcomingRelease> upcoming;
  final CatalogStats stats;

  bool get hasContent =>
      recent.isNotEmpty ||
      latestSeasons.isNotEmpty ||
      latestEpisodes.isNotEmpty ||
      upcoming.isNotEmpty;

  @override
  List<Object?> get props => [
    recent,
    latestSeasons,
    latestEpisodes,
    upcoming,
    stats,
  ];
}
