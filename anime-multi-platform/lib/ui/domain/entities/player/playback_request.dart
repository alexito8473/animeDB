import 'package:anime_multi_platform/ui/domain/entities/media/video_source.dart';

class PlaybackRequest {
  const PlaybackRequest({
    required this.title,
    required this.sources,
    required this.resumeKey,
    this.subtitle,
    this.posterUrl,
    this.nextPath,
    this.slug,
    this.mediaId,
    this.episodeId,
  });

  final String title;
  final String? subtitle;
  final Uri? posterUrl;
  final List<VideoSource> sources;
  final String resumeKey;
  final String? nextPath;
  final String? slug;
  final int? mediaId;
  final int? episodeId;

  VideoSource? get primarySource {
    for (final source in sources) {
      if (source.primary && source.isPlayable) {
        return source;
      }
    }
    for (final source in sources) {
      if (source.isPlayable) {
        return source;
      }
    }
    return sources.isEmpty ? null : sources.first;
  }

  bool get hasNext => nextPath != null && nextPath!.isNotEmpty;
}

class PlaybackUnavailableException implements Exception {
  const PlaybackUnavailableException(this.message);

  final String message;

  @override
  String toString() => message;
}
