import 'package:anime_multi_platform/shared/domain/media_enums.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/media_summary.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_media_page.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/catalog/catalog_bloc.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/catalog/catalog_event.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/catalog/catalog_state.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockGetMediaPage extends Mock implements GetMediaPage {}

void main() {
  late _MockGetMediaPage getMediaPage;

  const summary = MediaSummary(
    id: 1,
    title: 'Demo',
    slug: 'demo',
    category: MediaCategory.anime,
    format: MediaFormat.series,
    status: MediaStatus.finished,
    featured: false,
  );

  setUp(() {
    getMediaPage = _MockGetMediaPage();
  });

  blocTest<CatalogBloc, CatalogState>(
    'carga la primera página al iniciarse',
    build: () {
      when(
        () => getMediaPage(
          query: '',
          format: null,
          category: null,
          page: 0,
          size: 24,
          sort: 'title,asc',
        ),
      ).thenAnswer(
        (_) async => const MediaPage(
          items: [summary],
          page: 0,
          totalPages: 1,
          totalElements: 1,
        ),
      );
      return CatalogBloc(getMediaPage: getMediaPage);
    },
    act: (bloc) => bloc.add(const CatalogStarted()),
    expect: () => [
      isA<CatalogState>().having(
        (state) => state.status,
        'status',
        CatalogStatus.loading,
      ),
      isA<CatalogState>()
          .having((state) => state.status, 'status', CatalogStatus.success)
          .having((state) => state.items, 'items', [summary])
          .having((state) => state.totalElements, 'totalElements', 1),
    ],
    verify: (_) {
      verify(
        () => getMediaPage(
          query: '',
          format: null,
          category: null,
          page: 0,
          size: 24,
          sort: 'title,asc',
        ),
      ).called(1);
    },
  );

  blocTest<CatalogBloc, CatalogState>(
    'filtra por formato y vuelve a cargar',
    build: () {
      when(
        () => getMediaPage(
          query: '',
          format: MediaFormat.movie,
          category: null,
          page: 0,
          size: 24,
          sort: 'title,asc',
        ),
      ).thenAnswer(
        (_) async => const MediaPage(
          items: [],
          page: 0,
          totalPages: 0,
          totalElements: 0,
        ),
      );
      when(
        () => getMediaPage(
          query: '',
          format: null,
          category: null,
          page: 0,
          size: 24,
          sort: 'title,asc',
        ),
      ).thenAnswer(
        (_) async => const MediaPage(
          items: [],
          page: 0,
          totalPages: 0,
          totalElements: 0,
        ),
      );
      return CatalogBloc(getMediaPage: getMediaPage);
    },
    act: (bloc) async {
      bloc.add(const CatalogStarted());
      await Future<void>.delayed(Duration.zero);
      bloc.add(const CatalogFormatChanged(MediaFormat.movie));
    },
    skip: 2,
    expect: () => [
      isA<CatalogState>()
          .having((state) => state.status, 'status', CatalogStatus.loading)
          .having((state) => state.format, 'format', MediaFormat.movie),
      isA<CatalogState>()
          .having((state) => state.status, 'status', CatalogStatus.success)
          .having((state) => state.format, 'format', MediaFormat.movie),
    ],
  );
}
