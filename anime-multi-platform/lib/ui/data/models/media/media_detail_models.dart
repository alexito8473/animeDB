import 'package:anime_multi_platform/ui/domain/entities/media/media_detail.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/season.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/video_source.dart';

import '../../../../core/utils/json_utils.dart';
import '../../../../shared/domain/media_enums.dart';
import '../../../domain/entities/media/genre.dart';

typedef UrlResolver = Uri? Function(String? value);

class SubtitleModel {
  const SubtitleModel({
    required this.id,
    required this.languageCode,
    required this.label,
    required this.format,
    required this.isDefault,
    this.url,
  });

  final int id;
  final String languageCode;
  final String label;
  final String format;
  final bool isDefault;
  final String? url;

  factory SubtitleModel.fromJson(Map<String, dynamic> json) {
    return SubtitleModel(
      id: asIntOrZero(json['id']),
      languageCode: asNonEmptyString(json['languageCode']),
      label: asNonEmptyString(json['label'], fallback: 'Subtítulos'),
      format: asNonEmptyString(json['format']),
      isDefault: asBool(json['defaultSubtitle']),
      url: asString(json['url']),
    );
  }

  SubtitleTrackInfo toEntity(UrlResolver resolve) {
    return SubtitleTrackInfo(
      id: id,
      languageCode: languageCode,
      label: label,
      format: format,
      isDefault: isDefault,
      url: resolve(url),
    );
  }
}

class VideoSourceModel {
  const VideoSourceModel({
    required this.id,
    required this.label,
    required this.sourceType,
    required this.primary,
    required this.subtitles,
    this.quality,
    this.audioLanguage,
    this.mimeType,
    this.streamUrl,
    this.durationSeconds,
    this.sizeBytes,
  });

  final int id;
  final String label;
  final String sourceType;
  final String? quality;
  final String? audioLanguage;
  final String? mimeType;
  final bool primary;
  final String? streamUrl;
  final int? durationSeconds;
  final int? sizeBytes;
  final List<SubtitleModel> subtitles;

  factory VideoSourceModel.fromJson(Map<String, dynamic> json) {
    return VideoSourceModel(
      id: asIntOrZero(json['id']),
      label: asNonEmptyString(json['label']),
      sourceType: asNonEmptyString(json['sourceType']),
      quality: asString(json['quality']),
      audioLanguage: asString(json['audioLanguage']),
      mimeType: asString(json['mimeType']),
      primary: asBool(json['primary']),
      streamUrl: asString(json['streamUrl']),
      durationSeconds: asInt(json['durationSeconds']),
      sizeBytes: asInt(json['sizeBytes']),
      subtitles: asList(json['subtitles'])
          .map((item) => SubtitleModel.fromJson(asMap(item)))
          .toList(growable: false),
    );
  }

  VideoSource toEntity(UrlResolver resolve) {
    return VideoSource(
      id: id,
      label: label,
      sourceType: sourceType,
      quality: quality,
      audioLanguage: audioLanguage,
      mimeType: mimeType,
      primary: primary,
      streamUrl: resolve(streamUrl),
      durationSeconds: durationSeconds,
      sizeBytes: sizeBytes,
      subtitles: subtitles
          .map((subtitle) => subtitle.toEntity(resolve))
          .toList(growable: false),
    );
  }
}

class EpisodeModel {
  const EpisodeModel({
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
  final String? airDate;
  final EpisodeStatus status;
  final String? thumbnailUrl;
  final List<VideoSourceModel> videos;

  factory EpisodeModel.fromJson(Map<String, dynamic> json) {
    return EpisodeModel(
      id: asIntOrZero(json['id']),
      episodeNumber: asIntOrZero(json['episodeNumber']),
      title: asString(json['title']),
      synopsis: asString(json['synopsis']),
      durationSeconds: asInt(json['durationSeconds']),
      airDate: asString(json['airDate']),
      status: EpisodeStatus.fromApi(asString(json['status'])),
      thumbnailUrl: asString(json['thumbnailUrl']),
      videos: asList(json['videos'])
          .map((item) => VideoSourceModel.fromJson(asMap(item)))
          .toList(growable: false),
    );
  }

  Episode toEntity(UrlResolver resolve) {
    return Episode(
      id: id,
      episodeNumber: episodeNumber,
      title: title,
      synopsis: synopsis,
      durationSeconds: durationSeconds,
      airDate: airDate == null ? null : DateTime.tryParse(airDate!),
      status: status,
      thumbnailUrl: resolve(thumbnailUrl),
      videos: videos
          .map((video) => video.toEntity(resolve))
          .toList(growable: false),
    );
  }
}

class SeasonSummaryModel {
  const SeasonSummaryModel({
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
  final String? posterUrl;
  final String? backdropUrl;

  factory SeasonSummaryModel.fromJson(Map<String, dynamic> json) {
    return SeasonSummaryModel(
      id: asIntOrZero(json['id']),
      seasonNumber: asIntOrZero(json['seasonNumber']),
      title: asString(json['title']),
      synopsis: asString(json['synopsis']),
      releaseYear: asInt(json['releaseYear']),
      episodeCount: asIntOrZero(json['episodeCount']),
      posterUrl: asString(json['posterUrl']),
      backdropUrl: asString(json['backdropUrl']),
    );
  }

  SeasonSummary toEntity(UrlResolver resolve) {
    return SeasonSummary(
      id: id,
      seasonNumber: seasonNumber,
      title: title,
      synopsis: synopsis,
      releaseYear: releaseYear,
      episodeCount: episodeCount,
      posterUrl: resolve(posterUrl),
      backdropUrl: resolve(backdropUrl),
    );
  }
}

class SeasonModel {
  const SeasonModel({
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
  final String? posterUrl;
  final String? backdropUrl;
  final List<EpisodeModel> episodes;

  factory SeasonModel.fromJson(Map<String, dynamic> json) {
    return SeasonModel(
      id: asIntOrZero(json['id']),
      seasonNumber: asIntOrZero(json['seasonNumber']),
      title: asString(json['title']),
      synopsis: asString(json['synopsis']),
      releaseYear: asInt(json['releaseYear']),
      episodeCount: asIntOrZero(json['episodeCount']),
      posterUrl: asString(json['posterUrl']),
      backdropUrl: asString(json['backdropUrl']),
      episodes: asList(json['episodes'])
          .map((item) => EpisodeModel.fromJson(asMap(item)))
          .toList(growable: false),
    );
  }

  Season toEntity(UrlResolver resolve) {
    return Season(
      id: id,
      seasonNumber: seasonNumber,
      title: title,
      synopsis: synopsis,
      releaseYear: releaseYear,
      episodeCount: episodeCount,
      posterUrl: resolve(posterUrl),
      backdropUrl: resolve(backdropUrl),
      episodes: episodes
          .map((episode) => episode.toEntity(resolve))
          .toList(growable: false),
    );
  }
}

class GenreModel {
  const GenreModel({
    required this.id,
    required this.name,
    required this.slug,
    this.description,
  });

  final int id;
  final String name;
  final String slug;
  final String? description;

  factory GenreModel.fromJson(Map<String, dynamic> json) {
    return GenreModel(
      id: asIntOrZero(json['id']),
      name: asNonEmptyString(json['name']),
      slug: asNonEmptyString(json['slug']),
      description: asString(json['description']),
    );
  }

  Genre toEntity() {
    return Genre(id: id, name: name, slug: slug, description: description);
  }
}

class MediaDetailModel {
  const MediaDetailModel({
    required this.id,
    required this.title,
    required this.slug,
    required this.category,
    required this.format,
    required this.status,
    required this.featured,
    required this.gallery,
    required this.genres,
    required this.seasons,
    required this.videos,
    required this.seasonCount,
    required this.episodeCount,
    this.originalTitle,
    this.synopsis,
    this.releaseYear,
    this.endYear,
    this.minAge,
    this.durationMinutes,
    this.episodeDurationMinutes,
    this.country,
    this.studio,
    this.trailerUrl,
    this.posterUrl,
    this.backdropUrl,
  });

  final int id;
  final String title;
  final String? originalTitle;
  final String slug;
  final MediaCategory category;
  final MediaFormat format;
  final String? synopsis;
  final int? releaseYear;
  final int? endYear;
  final MediaStatus status;
  final int? minAge;
  final int? durationMinutes;
  final int? episodeDurationMinutes;
  final String? country;
  final String? studio;
  final String? trailerUrl;
  final bool featured;
  final String? posterUrl;
  final String? backdropUrl;
  final List<String> gallery;
  final List<GenreModel> genres;
  final List<SeasonSummaryModel> seasons;
  final List<VideoSourceModel> videos;
  final int seasonCount;
  final int episodeCount;

  factory MediaDetailModel.fromJson(Map<String, dynamic> json) {
    return MediaDetailModel(
      id: asIntOrZero(json['id']),
      title: asNonEmptyString(json['title'], fallback: 'Sin título'),
      originalTitle: asString(json['originalTitle']),
      slug: asNonEmptyString(json['slug']),
      category: MediaCategory.fromApi(asString(json['category'])),
      format: MediaFormat.fromApi(asString(json['format'])),
      synopsis: asString(json['synopsis']),
      releaseYear: asInt(json['releaseYear']),
      endYear: asInt(json['endYear']),
      status: MediaStatus.fromApi(asString(json['status'])),
      minAge: asInt(json['minAge']),
      durationMinutes: asInt(json['durationMinutes']),
      episodeDurationMinutes: asInt(json['episodeDurationMinutes']),
      country: asString(json['country']),
      studio: asString(json['studio']),
      trailerUrl: asString(json['trailerUrl']),
      featured: asBool(json['featured']),
      posterUrl: asString(json['posterUrl']),
      backdropUrl: asString(json['backdropUrl']),
      gallery: asList(json['gallery'])
          .map((item) => asString(asMap(item)['url']))
          .whereType<String>()
          .toList(growable: false),
      genres: asList(json['genres'])
          .map((item) => GenreModel.fromJson(asMap(item)))
          .toList(growable: false),
      seasons: asList(json['seasons'])
          .map((item) => SeasonSummaryModel.fromJson(asMap(item)))
          .toList(growable: false),
      videos: asList(json['videos'])
          .map((item) => VideoSourceModel.fromJson(asMap(item)))
          .toList(growable: false),
      seasonCount: asIntOrZero(json['seasonCount']),
      episodeCount: asIntOrZero(json['episodeCount']),
    );
  }

  MediaDetail toEntity(UrlResolver resolve) {
    return MediaDetail(
      id: id,
      title: title,
      originalTitle: originalTitle,
      slug: slug,
      category: category,
      format: format,
      synopsis: synopsis,
      releaseYear: releaseYear,
      endYear: endYear,
      status: status,
      minAge: minAge,
      durationMinutes: durationMinutes,
      episodeDurationMinutes: episodeDurationMinutes,
      country: country,
      studio: studio,
      trailerUrl: trailerUrl,
      featured: featured,
      posterUrl: resolve(posterUrl),
      backdropUrl: resolve(backdropUrl),
      gallery: gallery.map(resolve).whereType<Uri>().toList(growable: false),
      genres: genres.map((genre) => genre.toEntity()).toList(growable: false),
      seasons: seasons
          .map((season) => season.toEntity(resolve))
          .toList(growable: false),
      videos: videos
          .map((video) => video.toEntity(resolve))
          .toList(growable: false),
      seasonCount: seasonCount,
      episodeCount: episodeCount,
    );
  }
}
