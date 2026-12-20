import 'package:anime_multi_platform/app/theme/app_theme.dart';

import 'package:anime_multi_platform/shared/domain/media_enums.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/media_summary.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_featured_media.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_media_page.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/home/home_bloc.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/home/home_event.dart';
import 'package:anime_multi_platform/ui/presentation/screen/home/home_screen.dart';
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
    featured: false,
    releaseYear: 2024,
  );

  const movie = MediaSummary(
    id: 2,
    title: 'Película de prueba',
    slug: 'pelicula-de-prueba',
    category: MediaCategory.anime,
    format: MediaFormat.movie,
    status: MediaStatus.finished,
    featured: true,
    releaseYear: 2023,
  );

  setUp(() {
    getFeaturedMedia = _MockGetFeaturedMedia();
    getMediaPage = _MockGetMediaPage();
  });

  testWidgets('HomeScreen muestra series y películas', (tester) async {
    when(() => getFeaturedMedia(limit: 6))
        .thenAnswer((_) async => [series, movie]);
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

    final bloc = HomeBloc(
      getFeaturedMedia: getFeaturedMedia,
      getMediaPage: getMediaPage,
    )..add(const HomeStarted());
    addTearDown(bloc.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: BlocProvider.value(
          value: bloc,
          child: Scaffold(
            body: HomeScreen(onOpenCatalog: (_) {}, onSearch: () {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Series'), findsOneWidget);
    expect(find.text('Serie de prueba'), findsWidgets);

    await tester.scrollUntilVisible(
      find.text('Películas'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Películas'), findsOneWidget);
    expect(find.text('Película de prueba'), findsWidgets);
  });
}
