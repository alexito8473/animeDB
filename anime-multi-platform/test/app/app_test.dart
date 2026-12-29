import 'package:anime_multi_platform/app/account/account_controller.dart';
import 'package:anime_multi_platform/app/admin/admin_controller.dart';
import 'package:anime_multi_platform/app/app.dart';
import 'package:anime_multi_platform/app/input/input_mode_controller.dart';
import 'package:anime_multi_platform/app/theme/theme_controller.dart';
import 'package:anime_multi_platform/core/config/app_config.dart';
import 'package:anime_multi_platform/core/network/api_client.dart';
import 'package:anime_multi_platform/core/network/persistent_cookie_store.dart';
import 'package:anime_multi_platform/core/storage/playback_progress_store.dart';
import 'package:anime_multi_platform/shared/player/data/player_preferences.dart';
import 'package:anime_multi_platform/shared/player/presentation/playback_session.dart';
import 'package:anime_multi_platform/ui/data/repositories/account/account_repository.dart';
import 'package:anime_multi_platform/ui/data/repositories/admin/admin_repository.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_featured_media.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_home_feed.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_media_detail.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_media_page.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_season.dart';
import 'package:anime_multi_platform/ui/domain/usecases/player/build_episode_playback.dart';
import 'package:anime_multi_platform/ui/domain/usecases/player/build_movie_playback.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockGetFeaturedMedia extends Mock implements GetFeaturedMedia {}

class _MockGetHomeFeed extends Mock implements GetHomeFeed {}

class _MockGetMediaPage extends Mock implements GetMediaPage {}

class _MockGetMediaDetail extends Mock implements GetMediaDetail {}

class _MockGetSeason extends Mock implements GetSeason {}

class _MockBuildMoviePlayback extends Mock implements BuildMoviePlayback {}

class _MockBuildEpisodePlayback extends Mock implements BuildEpisodePlayback {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('construye la app sin la advertencia de Provider', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final appConfig = AppConfig.fromPreferences(preferences);

    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const SizedBox.shrink(),
        ),
      ],
    );

    final apiClient = ApiClient(appConfig, PersistentCookieStore(preferences));
    final accountRepository = AccountRepository(apiClient, appConfig);
    final adminRepository = AdminRepository(apiClient);

    await tester.pumpWidget(
      AnimeDbApp(
        themeController: ThemeController(preferences),
        inputModeController: InputModeController(preferences),
        playerPreferences: PlayerPreferences(preferences),
        router: router,
        appConfig: appConfig,
        apiClient: apiClient,
        progressStore: PlaybackProgressStore(preferences),
        playbackSessionController: PlaybackSessionController(
          PlaybackProgressStore(preferences),
        ),
        accountController: AccountController(accountRepository),
        adminController: AdminController(adminRepository),
        accountRepository: accountRepository,
        adminRepository: adminRepository,
        getFeaturedMedia: _MockGetFeaturedMedia(),
        getHomeFeed: _MockGetHomeFeed(),
        getMediaPage: _MockGetMediaPage(),
        getMediaDetail: _MockGetMediaDetail(),
        getSeason: _MockGetSeason(),
        buildMoviePlayback: _MockBuildMoviePlayback(),
        buildEpisodePlayback: _MockBuildEpisodePlayback(),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
