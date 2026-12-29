import '../../../../../core/utils/json_utils.dart';
import '../../../../../shared/domain/media_enums.dart';
import '../../../domain/entities/media/home_feed.dart';
import '../../../domain/entities/media/media_summary.dart';

class MediaSummaryModel {
  const MediaSummaryModel({
    required this.id,
    required this.title,
    required this.slug,
    required this.category,
    required this.format,
    required this.status,
    required this.featured,
    this.releaseYear,
    this.minAge,
    this.durationMinutes,
    this.episodeDurationMinutes,
    this.posterUrl,
    this.backdropUrl,
  });

  final int id;
  final String title;
  final String slug;
  final MediaCategory category;
  final MediaFormat format;
  final MediaStatus status;
  final bool featured;
  final int? releaseYear;
  final int? minAge;
  final int? durationMinutes;
  final int? episodeDurationMinutes;
  final String? posterUrl;
  final String? backdropUrl;

  factory MediaSummaryModel.fromJson(Map<String, dynamic> json) {
    return MediaSummaryModel(
      id: asIntOrZero(json['id']),
      title: asNonEmptyString(json['title'], fallback: 'Sin título'),
      slug: asNonEmptyString(json['slug']),
      category: MediaCategory.fromApi(asString(json['category'])),
      format: MediaFormat.fromApi(asString(json['format'])),
      status: MediaStatus.fromApi(asString(json['status'])),
      featured: asBool(json['featured']),
      releaseYear: asInt(json['releaseYear']),
      minAge: asInt(json['minAge']),
      durationMinutes: asInt(json['durationMinutes']),
      episodeDurationMinutes: asInt(json['episodeDurationMinutes']),
      posterUrl: asString(json['posterUrl']),
      backdropUrl: asString(json['backdropUrl']),
    );
  }

  MediaSummary toEntity(Uri? Function(String?) resolveUrl) {
    return MediaSummary(
      id: id,
      title: title,
      slug: slug,
      category: category,
      format: format,
      status: status,
      featured: featured,
      releaseYear: releaseYear,
      minAge: minAge,
      durationMinutes: durationMinutes,
      episodeDurationMinutes: episodeDurationMinutes,
      posterUrl: resolveUrl(posterUrl),
      backdropUrl: resolveUrl(backdropUrl),
    );
  }
}

class CatalogStatsModel {
  const CatalogStatsModel({
    required this.total,
    required this.anime,
    required this.series,
    required this.movies,
    required this.others,
  });

  final int total;
  final int anime;
  final int series;
  final int movies;
  final int others;

  factory CatalogStatsModel.fromJson(Map<String, dynamic> json) {
    return CatalogStatsModel(
      total: asIntOrZero(json['total']),
      anime: asIntOrZero(json['anime']),
      series: asIntOrZero(json['series']),
      movies: asIntOrZero(json['movies']),
      others: asIntOrZero(json['others']),
    );
  }

  CatalogStats toEntity() {
    return CatalogStats(
      total: total,
      anime: anime,
      series: series,
      movies: movies,
      others: others,
    );
  }
}

class LatestSeasonModel {
  const LatestSeasonModel({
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
  final String? posterUrl;
  final String? backdropUrl;
  final int? releaseYear;

  factory LatestSeasonModel.fromJson(Map<String, dynamic> json) {
    return LatestSeasonModel(
      mediaId: asIntOrZero(json['mediaId']),
      mediaSlug: asNonEmptyString(json['mediaSlug']),
      mediaTitle: asNonEmptyString(json['mediaTitle'], fallback: 'Sin título'),
      seasonNumber: asIntOrZero(json['seasonNumber']),
      seasonTitle: asString(json['seasonTitle']),
      posterUrl: asString(json['posterUrl']),
      backdropUrl: asString(json['backdropUrl']),
      releaseYear: asInt(json['releaseYear']),
      episodeCount: asIntOrZero(json['episodeCount']),
    );
  }

  LatestSeason toEntity(Uri? Function(String?) resolveUrl) {
    return LatestSeason(
      mediaId: mediaId,
      mediaSlug: mediaSlug,
      mediaTitle: mediaTitle,
      seasonNumber: seasonNumber,
      seasonTitle: seasonTitle,
      posterUrl: resolveUrl(posterUrl),
      backdropUrl: resolveUrl(backdropUrl),
      releaseYear: releaseYear,
      episodeCount: episodeCount,
    );
  }
}

class LatestEpisodeModel {
  const LatestEpisodeModel({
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
  final String? thumbnailUrl;
  final String? backdropUrl;
  final String? posterUrl;
  final int? durationSeconds;
  final DateTime? airDate;

  factory LatestEpisodeModel.fromJson(Map<String, dynamic> json) {
    final seasonNumber = asIntOrZero(json['seasonNumber']);
    final episodeNumber = asIntOrZero(json['episodeNumber']);
    final rawTitle = asString(json['title']);
    return LatestEpisodeModel(
      mediaId: asIntOrZero(json['mediaId']),
      mediaSlug: asNonEmptyString(json['mediaSlug']),
      mediaTitle: asNonEmptyString(json['mediaTitle'], fallback: 'Sin título'),
      seasonNumber: seasonNumber,
      episodeNumber: episodeNumber,
      title:
          rawTitle ??
          'Episodio $episodeNumber${seasonNumber > 0 ? ' de la temporada $seasonNumber' : ''}',
      thumbnailUrl: asString(json['thumbnailUrl']),
      backdropUrl: asString(json['backdropUrl']),
      posterUrl: asString(json['posterUrl']),
      durationSeconds: asInt(json['durationSeconds']),
      airDate: DateTime.tryParse(asString(json['airDate']) ?? ''),
      videoCount: asIntOrZero(json['videoCount']),
    );
  }

  LatestEpisode toEntity(Uri? Function(String?) resolveUrl) {
    return LatestEpisode(
      mediaId: mediaId,
      mediaSlug: mediaSlug,
      mediaTitle: mediaTitle,
      seasonNumber: seasonNumber,
      episodeNumber: episodeNumber,
      title: title,
      thumbnailUrl: resolveUrl(thumbnailUrl),
      backdropUrl: resolveUrl(backdropUrl),
      posterUrl: resolveUrl(posterUrl),
      durationSeconds: durationSeconds,
      airDate: airDate,
      videoCount: videoCount,
    );
  }
}

class UpcomingReleaseModel {
  const UpcomingReleaseModel({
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
  final String? imageUrl;
  final String? backdropUrl;
  final DateTime? airDate;
  final int? releaseYear;

  factory UpcomingReleaseModel.fromJson(Map<String, dynamic> json) {
    final type = asString(json['type']) == 'EPISODE'
        ? UpcomingReleaseType.episode
        : UpcomingReleaseType.media;
    final rawTitle = asString(json['title']);
    final episodeNumber = asInt(json['episodeNumber']);
    final fallbackTitle = type == UpcomingReleaseType.episode
        ? 'Episodio ${episodeNumber ?? 0}'
        : asNonEmptyString(json['mediaTitle'], fallback: 'Sin título');
    return UpcomingReleaseModel(
      type: type,
      mediaId: asIntOrZero(json['mediaId']),
      mediaSlug: asNonEmptyString(json['mediaSlug']),
      mediaTitle: asNonEmptyString(json['mediaTitle'], fallback: 'Sin título'),
      title: rawTitle ?? fallbackTitle,
      seasonNumber: asInt(json['seasonNumber']),
      episodeNumber: episodeNumber,
      imageUrl: asString(json['imageUrl']),
      backdropUrl: asString(json['backdropUrl']),
      airDate: DateTime.tryParse(asString(json['airDate']) ?? ''),
      releaseYear: asInt(json['releaseYear']),
    );
  }

  UpcomingRelease toEntity(Uri? Function(String?) resolveUrl) {
    return UpcomingRelease(
      type: type,
      mediaId: mediaId,
      mediaSlug: mediaSlug,
      mediaTitle: mediaTitle,
      title: title,
      seasonNumber: seasonNumber,
      episodeNumber: episodeNumber,
      imageUrl: resolveUrl(imageUrl),
      backdropUrl: resolveUrl(backdropUrl),
      airDate: airDate,
      releaseYear: releaseYear,
    );
  }
}

class HomeFeedModel {
  const HomeFeedModel({
    required this.recent,
    required this.latestSeasons,
    required this.latestEpisodes,
    required this.upcoming,
    required this.stats,
  });

  final List<MediaSummaryModel> recent;
  final List<LatestSeasonModel> latestSeasons;
  final List<LatestEpisodeModel> latestEpisodes;
  final List<UpcomingReleaseModel> upcoming;
  final CatalogStatsModel stats;

  factory HomeFeedModel.fromJson(Map<String, dynamic> json) {
    return HomeFeedModel(
      recent: asList(json['recent'])
          .map((item) => MediaSummaryModel.fromJson(asMap(item)))
          .toList(growable: false),
      latestSeasons: asList(json['latestSeasons'])
          .map((item) => LatestSeasonModel.fromJson(asMap(item)))
          .toList(growable: false),
      latestEpisodes: asList(json['latestEpisodes'])
          .map((item) => LatestEpisodeModel.fromJson(asMap(item)))
          .toList(growable: false),
      upcoming: asList(json['upcoming'])
          .map((item) => UpcomingReleaseModel.fromJson(asMap(item)))
          .toList(growable: false),
      stats: CatalogStatsModel.fromJson(asMap(json['stats'])),
    );
  }

  HomeFeed toEntity(Uri? Function(String?) resolveUrl) {
    return HomeFeed(
      recent: recent
          .map((model) => model.toEntity(resolveUrl))
          .toList(growable: false),
      latestSeasons: latestSeasons
          .map((model) => model.toEntity(resolveUrl))
          .toList(growable: false),
      latestEpisodes: latestEpisodes
          .map((model) => model.toEntity(resolveUrl))
          .toList(growable: false),
      upcoming: upcoming
          .map((model) => model.toEntity(resolveUrl))
          .toList(growable: false),
      stats: stats.toEntity(),
    );
  }
}

class PageModel<T> {
  const PageModel({
    required this.content,
    required this.number,
    required this.totalPages,
    required this.totalElements,
  });

  final List<T> content;
  final int number;
  final int totalPages;
  final int totalElements;

  factory PageModel.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) itemFromJson,
  ) {
    final content = asList(json['content'])
        .map((item) => itemFromJson(asMap(item)))
        .toList(growable: false);

    return PageModel(
      content: content,
      number: asInt(json['number']) ?? 0,
      totalPages: asInt(json['totalPages']) ?? (content.isEmpty ? 0 : 1),
      totalElements: asInt(json['totalElements']) ?? content.length,
    );
  }
}
