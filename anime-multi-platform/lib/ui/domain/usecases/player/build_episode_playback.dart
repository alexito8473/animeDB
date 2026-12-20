import 'package:anime_multi_platform/ui/domain/entities/media/season.dart';
import 'package:anime_multi_platform/ui/domain/entities/player/playback_request.dart';
import 'package:anime_multi_platform/ui/domain/repositories/media/media_detail_repository.dart';

class BuildEpisodePlayback {
  const BuildEpisodePlayback(this._repository);

  final MediaDetailRepository _repository;

  Future<PlaybackRequest> call(
    String slug,
    int seasonNumber,
    int episodeNumber,
  ) async {
    final season = await _repository.season(slug, seasonNumber);

    final index = season.episodes.indexWhere(
      (episode) => episode.episodeNumber == episodeNumber,
    );
    if (index < 0) {
      throw PlaybackUnavailableException(
        'No se encontró el episodio $episodeNumber de la temporada $seasonNumber.',
      );
    }

    final episode = season.episodes[index];
    final sources = episode.videos
        .where((source) => source.streamUrl != null)
        .toList(growable: false);
    if (sources.isEmpty) {
      throw PlaybackUnavailableException(
        'El episodio ${episode.episodeNumber} no tiene fuentes de vídeo disponibles.',
      );
    }

    return PlaybackRequest(
      title: episode.displayTitle,
      subtitle: season.displayTitle,
      posterUrl: episode.thumbnailUrl ?? season.backdropUrl ?? season.posterUrl,
      sources: sources,
      resumeKey: 'episode:$slug:$seasonNumber:$episodeNumber',
      nextPath: _nextPath(season, index, slug, seasonNumber),
      slug: slug,
      episodeId: episode.id,
    );
  }

  String? _nextPath(
    Season season,
    int currentIndex,
    String slug,
    int seasonNumber,
  ) {
    for (
      var index = currentIndex + 1;
      index < season.episodes.length;
      index++
    ) {
      final candidate = season.episodes[index];
      if (candidate.videos.any((source) => source.isPlayable)) {
        final encodedSlug = Uri.encodeComponent(slug);
        return '/watch/$encodedSlug/$seasonNumber/${candidate.episodeNumber}';
      }
    }
    return null;
  }
}
