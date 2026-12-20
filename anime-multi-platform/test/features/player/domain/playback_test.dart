import 'package:anime_multi_platform/shared/domain/media_enums.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/media_detail.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/season.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/video_source.dart';
import 'package:anime_multi_platform/ui/domain/entities/player/playback_request.dart';
import 'package:anime_multi_platform/ui/domain/repositories/media/media_detail_repository.dart';
import 'package:anime_multi_platform/ui/domain/usecases/player/build_episode_playback.dart';
import 'package:anime_multi_platform/ui/domain/usecases/player/build_movie_playback.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockMediaDetailRepository extends Mock
    implements MediaDetailRepository {}

void main() {
  late _MockMediaDetailRepository repository;

  setUp(() {
    repository = _MockMediaDetailRepository();
  });

  group('PlaybackRequest', () {
    test('prefiere la fuente principal reproducible', () {
      final request = PlaybackRequest(
        title: 'Demo',
        resumeKey: 'movie:demo',
        sources: [
          _source(1),
          _source(2, primary: true, playable: false),
          _source(3, primary: true),
        ],
      );

      expect(request.primarySource?.id, 3);
      expect(request.hasNext, isFalse);
    });

    test('usa la primera fuente reproducible si no hay principal', () {
      final request = PlaybackRequest(
        title: 'Demo',
        resumeKey: 'movie:demo',
        sources: [_source(1, playable: false), _source(2), _source(3)],
      );

      expect(request.primarySource?.id, 2);
    });
  });

  group('BuildMoviePlayback', () {
    test('descarta fuentes sin stream y prepara la petición', () async {
      when(() => repository.detail('demo')).thenAnswer(
        (_) async =>
            _detail([_source(1, playable: false), _source(2, primary: true)]),
      );

      final request = await BuildMoviePlayback(repository)('demo');

      expect(request.title, 'Demo');
      expect(request.resumeKey, 'movie:demo');
      expect(request.sources, hasLength(1));
      expect(request.primarySource?.id, 2);
      expect(request.nextPath, isNull);
    });

    test('falla si no hay ninguna fuente reproducible', () async {
      when(() => repository.detail('demo'))
          .thenAnswer((_) async => _detail([_source(1, playable: false)]));

      expect(
        () => BuildMoviePlayback(repository)('demo'),
        throwsA(isA<PlaybackUnavailableException>()),
      );
    });
  });

  group('BuildEpisodePlayback', () {
    test('construye la petición y enlaza el siguiente episodio', () async {
      when(() => repository.season('demo', 1))
          .thenAnswer((_) async => _season());

      final request = await BuildEpisodePlayback(repository)('demo', 1, 1);

      expect(request.title, 'Episodio 1');
      expect(request.subtitle, 'Temporada 1');
      expect(request.resumeKey, 'episode:demo:1:1');
      expect(request.primarySource?.id, 1);
      expect(request.nextPath, '/watch/demo/1/3');
    });

    test('falla si el episodio no existe en la temporada', () async {
      when(() => repository.season('demo', 1))
          .thenAnswer((_) async => _season());

      expect(
        () => BuildEpisodePlayback(repository)('demo', 1, 99),
        throwsA(isA<PlaybackUnavailableException>()),
      );
    });

    test('falla si el episodio no tiene fuentes', () async {
      when(() => repository.season('demo', 1))
          .thenAnswer((_) async => _season());

      expect(
        () => BuildEpisodePlayback(repository)('demo', 1, 2),
        throwsA(isA<PlaybackUnavailableException>()),
      );
    });
  });
}

VideoSource _source(int id, {bool primary = false, bool playable = true}) {
  return VideoSource(
    id: id,
    label: 'Fuente $id',
    sourceType: 'HLS',
    primary: primary,
    streamUrl: playable
        ? Uri.parse('http://localhost:4000/api/streaming/sources/$id')
        : null,
    subtitles: const [],
  );
}

Episode _episode(int number, {bool playable = true}) {
  return Episode(
    id: number,
    episodeNumber: number,
    status: EpisodeStatus.active,
    videos: [if (playable) _source(number)],
  );
}

Season _season() {
  return Season(
    id: 1,
    seasonNumber: 1,
    episodeCount: 3,
    episodes: [_episode(1), _episode(2, playable: false), _episode(3)],
  );
}

MediaDetail _detail(List<VideoSource> videos) {
  return MediaDetail(
    id: 1,
    title: 'Demo',
    slug: 'demo',
    category: MediaCategory.anime,
    format: MediaFormat.movie,
    status: MediaStatus.finished,
    featured: false,
    seasons: const [],
    videos: videos,
    genres: const [],
    gallery: const [],
    seasonCount: 0,
    episodeCount: 0,
    releaseYear: 2024,
  );
}
