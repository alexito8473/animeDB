import '../../../../../shared/domain/media_enums.dart';

class MediaSummary {
  const MediaSummary({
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
  final Uri? posterUrl;
  final Uri? backdropUrl;
}

class MediaPage {
  const MediaPage({
    required this.items,
    required this.page,
    required this.totalPages,
    required this.totalElements,
  });

  final List<MediaSummary> items;
  final int page;
  final int totalPages;
  final int totalElements;

  bool get hasNext => page + 1 < totalPages;
}
