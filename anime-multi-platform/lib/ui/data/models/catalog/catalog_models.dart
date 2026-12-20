import '../../../../../core/utils/json_utils.dart';
import '../../../../../shared/domain/media_enums.dart';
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
