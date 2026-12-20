import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/domain/media_enums.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/media_summary.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_featured_media.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_media_page.dart';
import 'package:anime_multi_platform/ui/presentation/page/home/home_page.dart';
import 'package:anime_multi_platform/ui/presentation/screen/catalog/catalog_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _MockGetFeaturedMedia extends Mock implements GetFeaturedMedia {}

class _MockGetMediaPage extends Mock implements GetMediaPage {}

void main() {
  late _MockGetFeaturedMedia getFeaturedMedia;
  late _MockGetMediaPage getMediaPage;

  const series = MediaSummary(
    id: 1,
    title: 'Serie de prueba',
    slug: 'serie-de-prueba',
    category: MediaCategory.anime,
    format: MediaFormat.series,
    status: MediaStatus.finished,
    featured: true,
    releaseYear: 2024,
  );

  const movie = MediaSummary(
    id: 2,
    title: 'Película de prueba',
    slug: 'pelicula-de-prueba',
    category: MediaCategory.anime,
    format: MediaFormat.movie,
    status: MediaStatus.finished,
    featured: false,
    releaseYear: 2023,
  );

  const catalogPage = MediaPage(
    items: [series, movie],
    page: 0,
    totalPages: 1,
    totalElements: 2,
  );

  setUp(() {
    getFeaturedMedia = _MockGetFeaturedMedia();
    getMediaPage = _MockGetMediaPage();

    when(() => getFeaturedMedia(limit: 6)).thenAnswer((_) async => [series]);
    when(
      () =>
          getMediaPage(format: MediaFormat.series, size: 14, sort: 'title,asc'),
    ).thenAnswer(
      (_) async => const MediaPage(
        items: [series],
        page: 0,
        totalPages: 1,
        totalElements: 1,
      ),
    );
    when(
      () =>
          getMediaPage(format: MediaFormat.movie, size: 14, sort: 'title,asc'),
    ).thenAnswer(
      (_) async => const MediaPage(
        items: [movie],
        page: 0,
        totalPages: 1,
        totalElements: 1,
      ),
    );
    when(
      () => getMediaPage(
        query: '',
        format: null,
        page: 0,
        size: 24,
        sort: 'title,asc',
      ),
    ).thenAnswer((_) async => catalogPage);
    when(
      () => getMediaPage(
        query: '',
        format: MediaFormat.series,
        page: 0,
        size: 24,
        sort: 'title,asc',
      ),
    ).thenAnswer((_) async => catalogPage);
    when(
      () => getMediaPage(
        query: '',
        format: MediaFormat.movie,
        page: 0,
        size: 24,
        sort: 'title,asc',
      ),
    ).thenAnswer((_) async => catalogPage);
  });

  Future<void> pumpShell(WidgetTester tester) async {
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<GetFeaturedMedia>.value(value: getFeaturedMedia),
          RepositoryProvider<GetMediaPage>.value(value: getMediaPage),
        ],
        child: MaterialApp(theme: AppTheme.dark(), home: const HomePage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('mantiene los screens y sus BLoCs al cambiar de pestaña', (
    tester,
  ) async {
    await pumpShell(tester);

    expect(find.text('Series'), findsOneWidget);
    expect(find.text('Serie de prueba'), findsWidgets);

    await tester.tap(find.byIcon(Icons.explore_outlined));
    await tester.pumpAndSettle();

    expect(find.byType(CatalogScreen), findsOneWidget);

    await tester.tap(find.byIcon(Icons.home_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Series'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.explore_outlined));
    await tester.pumpAndSettle();

    // Al volver al catálogo no se recrea el BLoC ni se repite la petición.
    verify(
      () => getMediaPage(
        query: '',
        format: null,
        page: 0,
        size: 24,
        sort: 'title,asc',
      ),
    ).called(1);
    verify(() => getFeaturedMedia(limit: 6)).called(1);
  });

  testWidgets('abre el catálogo con el formato elegido en Inicio', (
    tester,
  ) async {
    await pumpShell(tester);

    final seeAll = find.text('Ver todo').first;
    await tester.ensureVisible(seeAll);
    await tester.pumpAndSettle();
    await tester.tap(seeAll);
    await tester.pumpAndSettle();

    expect(find.byType(CatalogScreen), findsOneWidget);
    verify(
      () => getMediaPage(
        query: '',
        format: MediaFormat.series,
        page: 0,
        size: 24,
        sort: 'title,asc',
      ),
    ).called(1);
  });
}
