import 'package:anime_multi_platform/app/account/account_controller.dart';
import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/domain/media_enums.dart';
import 'package:anime_multi_platform/ui/data/repositories/account/account_repository.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/home_feed.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/media_summary.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_featured_media.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_home_feed.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_media_page.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/home/home_bloc.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/home/home_event.dart';
import 'package:anime_multi_platform/ui/presentation/screen/home/home_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

class _MockGetFeaturedMedia extends Mock implements GetFeaturedMedia {}

class _MockGetHomeFeed extends Mock implements GetHomeFeed {}

class _MockGetMediaPage extends Mock implements GetMediaPage {}

class _MockAccountRepository extends Mock implements AccountRepository {}

void main() {
  late _MockGetFeaturedMedia getFeaturedMedia;
  late _MockGetHomeFeed getHomeFeed;
  late _MockGetMediaPage getMediaPage;
  late _MockAccountRepository accountRepository;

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
    getHomeFeed = _MockGetHomeFeed();
    getMediaPage = _MockGetMediaPage();
    accountRepository = _MockAccountRepository();
  });

  testWidgets('HomeScreen muestra los atajos y las filas del catálogo', (
    tester,
  ) async {
    when(() => getFeaturedMedia(limit: 6))
        .thenAnswer((_) async => [series, movie]);
    when(() => getHomeFeed(limit: 12)).thenAnswer(
      (_) async => const HomeFeed(
        recent: [series, movie],
        stats: CatalogStats(
          total: 2,
          anime: 1,
          series: 1,
          movies: 0,
          others: 0,
        ),
      ),
    );
    when(
      () => getMediaPage(
        category: MediaCategory.anime,
        size: 14,
        sort: 'title,asc',
      ),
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
      getHomeFeed: getHomeFeed,
      getMediaPage: getMediaPage,
    )..add(const HomeStarted());
    addTearDown(bloc.close);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AccountController>.value(
            value: AccountController(accountRepository),
          ),
          Provider<AccountRepository>.value(value: accountRepository),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: BlocProvider.value(
            value: bloc,
            child: Scaffold(
              body: HomeScreen(
                onOpenCatalog: ({format, category}) {},
                onSearch: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Explora por categoría'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Recién llegados'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Recién llegados'), findsOneWidget);
    expect(find.text('Serie de prueba'), findsWidgets);

    await tester.scrollUntilVisible(
      find.text('Series y caricaturas'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Series y caricaturas'), findsOneWidget);
    expect(find.text('Serie de prueba'), findsWidgets);

    await tester.scrollUntilVisible(
      find.text('Películas'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Película de prueba'), findsWidgets);
  });
}
