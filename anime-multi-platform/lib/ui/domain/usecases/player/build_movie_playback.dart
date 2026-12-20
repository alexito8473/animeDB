import 'package:anime_multi_platform/ui/domain/entities/player/playback_request.dart';
import 'package:anime_multi_platform/ui/domain/repositories/media/media_detail_repository.dart';

class BuildMoviePlayback {
  const BuildMoviePlayback(this._repository);

  final MediaDetailRepository _repository;

  Future<PlaybackRequest> call(String slug) async {
    final detail = await _repository.detail(slug);
    final sources = detail.videos
        .where((source) => source.streamUrl != null)
        .toList(growable: false);

    if (sources.isEmpty) {
      throw const PlaybackUnavailableException(
        'Este título no tiene fuentes de vídeo disponibles.',
      );
    }

    final metadata = <String>[
      detail.format.label,
      if (detail.releaseYear != null) '${detail.releaseYear}',
    ];

    return PlaybackRequest(
      title: detail.title,
      subtitle: metadata.join(' · '),
      posterUrl: detail.backdropUrl ?? detail.posterUrl,
      sources: sources,
      resumeKey: 'movie:$slug',
      slug: slug,
      mediaId: detail.id,
    );
  }
}
