import '../../../../shared/domain/media_enums.dart';
import '../../../../ui/domain/entities/media/genre.dart';
import 'season.dart';
import 'video_source.dart';

class MediaDetail {
  const MediaDetail({
    required this.id,
    required this.title,
    required this.slug,
    required this.category,
    required this.format,
    required this.status,
    required this.featured,
    required this.seasons,
    required this.videos,
    required this.genres,
    required this.gallery,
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
  final Uri? posterUrl;
  final Uri? backdropUrl;
  final List<Uri> gallery;
  final List<Genre> genres;
  final List<SeasonSummary> seasons;
  final List<VideoSource> videos;
  final int seasonCount;
  final int episodeCount;

  bool get hasSeasons => seasons.isNotEmpty;

  bool get hasMovieVideo => videos.any((video) => video.isPlayable);
}
