import '../../../../shared/domain/media_enums.dart';
import 'video_source.dart';

class SeasonSummary {
  const SeasonSummary({
    required this.id,
    required this.seasonNumber,
    required this.episodeCount,
    this.title,
    this.synopsis,
    this.releaseYear,
    this.posterUrl,
    this.backdropUrl,
  });

  final int id;
  final int seasonNumber;
  final String? title;
  final String? synopsis;
  final int? releaseYear;
  final int episodeCount;
  final Uri? posterUrl;
  final Uri? backdropUrl;

  String get displayTitle {
    final value = title?.trim();
    if (value != null && value.isNotEmpty) {
      return value;
    }
    return seasonNumber == 0 ? 'Especiales' : 'Temporada $seasonNumber';
  }
}

class Season {
  const Season({
    required this.id,
    required this.seasonNumber,
    required this.episodeCount,
    required this.episodes,
    this.title,
    this.synopsis,
    this.releaseYear,
    this.posterUrl,
    this.backdropUrl,
  });

  final int id;
  final int seasonNumber;
  final String? title;
  final String? synopsis;
  final int? releaseYear;
  final int episodeCount;
  final Uri? posterUrl;
  final Uri? backdropUrl;
  final List<Episode> episodes;

  String get displayTitle {
    final value = title?.trim();
    if (value != null && value.isNotEmpty) {
      return value;
    }
    return seasonNumber == 0 ? 'Especiales' : 'Temporada $seasonNumber';
  }
}

class Episode {
  const Episode({
    required this.id,
    required this.episodeNumber,
    required this.status,
    required this.videos,
    this.title,
    this.synopsis,
    this.durationSeconds,
    this.airDate,
    this.thumbnailUrl,
  });

  final int id;
  final int episodeNumber;
  final String? title;
  final String? synopsis;
  final int? durationSeconds;
  final DateTime? airDate;
  final EpisodeStatus status;
  final Uri? thumbnailUrl;
  final List<VideoSource> videos;

  String get displayTitle {
    final value = title?.trim();
    if (value != null && value.isNotEmpty) {
      return value;
    }
    return 'Episodio $episodeNumber';
  }

  bool get isPlayable => videos.any((video) => video.isPlayable);
}
