import '../../../../core/utils/json_utils.dart';
import '../../models/catalog/catalog_models.dart';

class AccountSession {
  const AccountSession({
    required this.id,
    required this.email,
    this.name,
    this.mustChangePassword = false,
    this.createdAt,
    this.lastLoginAt,
  });

  final int id;
  final String email;
  final String? name;
  final bool mustChangePassword;
  final DateTime? createdAt;
  final DateTime? lastLoginAt;

  String get displayName {
    final trimmed = name?.trim();
    return trimmed == null || trimmed.isEmpty ? email : trimmed;
  }

  factory AccountSession.fromJson(Map<String, dynamic> json) {
    return AccountSession(
      id: asIntOrZero(json['id']),
      email: asNonEmptyString(json['email']),
      name: asString(json['name']),
      mustChangePassword: asBool(json['mustChangePassword']),
      createdAt: DateTime.tryParse(asString(json['createdAt']) ?? ''),
      lastLoginAt: DateTime.tryParse(asString(json['lastLoginAt']) ?? ''),
    );
  }
}

class AccountSummary {
  const AccountSummary({
    required this.accountId,
    required this.favorites,
    required this.mediaRatings,
    required this.episodesCompleted,
    required this.inProgress,
    this.name,
    this.email,
  });

  final int accountId;
  final String? name;
  final String? email;
  final int favorites;
  final int mediaRatings;
  final int episodesCompleted;
  final int inProgress;

  factory AccountSummary.fromJson(Map<String, dynamic> json) {
    return AccountSummary(
      accountId: asIntOrZero(json['accountId']),
      name: asString(json['name']),
      email: asString(json['email']),
      favorites: asIntOrZero(json['favorites']),
      mediaRatings: asIntOrZero(json['mediaRatings']),
      episodesCompleted: asIntOrZero(json['episodesCompleted']),
      inProgress: asIntOrZero(json['inProgress']),
    );
  }
}

class EpisodeUserState {
  const EpisodeUserState({
    required this.episodeId,
    required this.episodeNumber,
    required this.positionSeconds,
    required this.durationSeconds,
    required this.completed,
    this.rating,
  });

  final int episodeId;
  final int episodeNumber;
  final int positionSeconds;
  final int? durationSeconds;
  final bool completed;
  final int? rating;

  factory EpisodeUserState.fromJson(Map<String, dynamic> json) {
    return EpisodeUserState(
      episodeId: asIntOrZero(json['episodeId']),
      episodeNumber: asIntOrZero(json['episodeNumber']),
      positionSeconds: asIntOrZero(json['positionSeconds']),
      durationSeconds: asInt(json['durationSeconds']),
      completed: asBool(json['completed']),
      rating: asInt(json['rating']),
    );
  }
}

class SeasonUserState {
  const SeasonUserState({required this.seasonNumber, required this.watched});

  final int seasonNumber;
  final bool watched;

  factory SeasonUserState.fromJson(Map<String, dynamic> json) {
    return SeasonUserState(
      seasonNumber: asIntOrZero(json['seasonNumber']),
      watched: asBool(json['watched']),
    );
  }
}

class MediaUserState {
  const MediaUserState({
    required this.mediaId,
    required this.favorite,
    required this.watched,
    required this.positionSeconds,
    required this.episodes,
    required this.seasons,
    this.rating,
  });

  final int mediaId;
  final bool favorite;
  final int? rating;
  final bool watched;
  final int positionSeconds;
  final List<EpisodeUserState> episodes;
  final List<SeasonUserState> seasons;

  EpisodeUserState? episode(int episodeId) {
    for (final item in episodes) {
      if (item.episodeId == episodeId) {
        return item;
      }
    }
    return null;
  }

  bool seasonWatched(int seasonNumber) {
    for (final item in seasons) {
      if (item.seasonNumber == seasonNumber) {
        return item.watched;
      }
    }
    return false;
  }

  factory MediaUserState.fromJson(Map<String, dynamic> json) {
    return MediaUserState(
      mediaId: asIntOrZero(json['mediaId']),
      favorite: asBool(json['favorite']),
      rating: asInt(json['rating']),
      watched: asBool(json['watched']),
      positionSeconds: asIntOrZero(json['positionSeconds']),
      episodes: asList(json['episodes'])
          .map((item) => EpisodeUserState.fromJson(asMap(item)))
          .toList(growable: false),
      seasons: asList(json['seasons'])
          .map((item) => SeasonUserState.fromJson(asMap(item)))
          .toList(growable: false),
    );
  }
}

class WatchProgress {
  const WatchProgress({
    required this.mediaId,
    required this.mediaTitle,
    required this.mediaSlug,
    required this.positionSeconds,
    required this.completed,
    required this.percent,
    this.posterUrl,
    this.episodeId,
    this.seasonNumber,
    this.episodeNumber,
    this.episodeTitle,
    this.durationSeconds,
    this.updatedAt,
  });

  final int mediaId;
  final String mediaTitle;
  final String mediaSlug;
  final Uri? posterUrl;
  final int? episodeId;
  final int? seasonNumber;
  final int? episodeNumber;
  final String? episodeTitle;
  final int positionSeconds;
  final int? durationSeconds;
  final bool completed;
  final int percent;
  final DateTime? updatedAt;

  String get label {
    if (episodeNumber == null) {
      return 'Película';
    }
    final prefix = 'T${seasonNumber ?? '?'}E$episodeNumber';
    final title = episodeTitle?.trim();
    return title == null || title.isEmpty ? prefix : '$prefix · $title';
  }

  String get resumePath {
    final slug = Uri.encodeComponent(mediaSlug);
    if (episodeNumber != null && seasonNumber != null) {
      return '/watch/$slug/$seasonNumber/$episodeNumber';
    }
    return '/watch/$slug';
  }

  factory WatchProgress.fromJson(
    Map<String, dynamic> json,
    Uri? Function(String?) resolveUrl,
  ) {
    return WatchProgress(
      mediaId: asIntOrZero(json['mediaId']),
      mediaTitle: asNonEmptyString(json['mediaTitle'], fallback: 'Sin título'),
      mediaSlug: asNonEmptyString(json['mediaSlug']),
      posterUrl: resolveUrl(asString(json['posterUrl'])),
      episodeId: asInt(json['episodeId']),
      seasonNumber: asInt(json['seasonNumber']),
      episodeNumber: asInt(json['episodeNumber']),
      episodeTitle: asString(json['episodeTitle']),
      positionSeconds: asIntOrZero(json['positionSeconds']),
      durationSeconds: asInt(json['durationSeconds']),
      completed: asBool(json['completed']),
      percent: asIntOrZero(json['percent']),
      updatedAt: DateTime.tryParse(asString(json['updatedAt']) ?? ''),
    );
  }
}

class RatedMedia {
  const RatedMedia({required this.media, required this.rating, this.ratedAt});

  final MediaSummaryModel media;
  final int rating;
  final DateTime? ratedAt;

  factory RatedMedia.fromJson(Map<String, dynamic> json) {
    return RatedMedia(
      media: MediaSummaryModel.fromJson(asMap(json['media'])),
      rating: asIntOrZero(json['rating']),
      ratedAt: DateTime.tryParse(asString(json['ratedAt']) ?? ''),
    );
  }
}

class Recommendation {
  const Recommendation({
    required this.media,
    required this.score,
    required this.matchedGenres,
    required this.reason,
  });

  final MediaSummaryModel media;
  final double score;
  final List<String> matchedGenres;
  final String reason;

  factory Recommendation.fromJson(Map<String, dynamic> json) {
    final score = json['score'];
    return Recommendation(
      media: MediaSummaryModel.fromJson(asMap(json['media'])),
      score: score is num ? score.toDouble() : 0,
      matchedGenres: asList(json['matchedGenres'])
          .map((item) => asString(item))
          .whereType<String>()
          .toList(growable: false),
      reason: asNonEmptyString(json['reason']),
    );
  }
}

/// Datos auxiliares para los formularios de administración.
class MediaOption {
  const MediaOption({
    required this.id,
    required this.title,
    required this.slug,
  });

  final int id;
  final String title;
  final String slug;

  factory MediaOption.fromJson(Map<String, dynamic> json) {
    return MediaOption(
      id: asIntOrZero(json['id']),
      title: asNonEmptyString(json['title'], fallback: 'Sin título'),
      slug: asNonEmptyString(json['slug']),
    );
  }
}

/// Enumeraciones usadas por los formularios de administración.
const mediaCategoryValues = ['ANIME', 'CARTOON', 'LIVE_ACTION', 'OTHER'];
const mediaFormatValues = ['SERIES', 'MOVIE', 'OVA', 'ONA', 'SPECIAL', 'SHORT'];
const mediaStatusValues = ['ONGOING', 'FINISHED', 'UPCOMING', 'CANCELLED'];
const demographicValues = [
  'SHOUNEN',
  'SEINEN',
  'SHOJO',
  'JOSEI',
  'KODOMO',
  'NONE',
];
const sourceTypeValues = ['URL', 'LOCAL'];
const subtitleFormatValues = ['SRT', 'VTT', 'ASS', 'SSA'];
const episodeStatusValues = ['ACTIVE', 'INACTIVE', 'UPCOMING'];
const imageOwnerTypeValues = ['MEDIA', 'SEASON', 'EPISODE', 'PROFILE'];
const imageTypeValues = [
  'POSTER',
  'BACKDROP',
  'GALLERY',
  'THUMBNAIL',
  'AVATAR',
  'LOGO',
];
