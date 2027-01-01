import 'package:anime_multi_platform/ui/data/datasources/catalog/catalog_remote_data_source.dart';
import 'package:anime_multi_platform/ui/data/datasources/media/media_detail_remote_data_source.dart';
import 'package:anime_multi_platform/ui/data/repositories/account/account_repository.dart';
import 'package:anime_multi_platform/ui/data/repositories/admin/admin_repository.dart';
import 'package:anime_multi_platform/ui/data/repositories/catalog/catalog_repository_impl.dart';
import 'package:anime_multi_platform/ui/data/repositories/media/media_detail_repository_impl.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_featured_media.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_home_feed.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_media_detail.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_media_page.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_season.dart';
import 'package:anime_multi_platform/ui/domain/usecases/player/build_episode_playback.dart';
import 'package:anime_multi_platform/ui/domain/usecases/player/build_movie_playback.dart';
import 'package:flutter/widgets.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/account/account_controller.dart';
import 'app/admin/admin_controller.dart';
import 'app/app.dart';
import 'app/input/input_mode_controller.dart';
import 'app/router/app_router.dart';
import 'app/theme/theme_controller.dart';
import 'core/config/app_config.dart';
import 'core/network/api_client.dart';
import 'core/network/persistent_cookie_store.dart';
import 'core/storage/playback_progress_store.dart';
import 'shared/player/data/player_preferences.dart';
import 'shared/player/presentation/playback_session.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();

  final preferences = await SharedPreferences.getInstance();
  final appConfig = AppConfig.fromPreferences(preferences);
  final themeController = ThemeController(preferences);
  final inputModeController = InputModeController(preferences);
  final playerPreferences = PlayerPreferences(preferences);
  final cookieStore = PersistentCookieStore(preferences);
  final apiClient = ApiClient(appConfig, cookieStore);
  final progressStore = PlaybackProgressStore(preferences);
  final playbackSessionController = PlaybackSessionController(progressStore);

  final catalogRepository = CatalogRepositoryImpl(
    CatalogRemoteDataSource(apiClient),
    appConfig,
  );
  final mediaDetailRepository = MediaDetailRepositoryImpl(
    MediaDetailRemoteDataSource(apiClient),
    appConfig,
  );

  final accountRepository = AccountRepository(apiClient, appConfig);
  final adminRepository = AdminRepository(apiClient);
  final accountController = AccountController(accountRepository);
  final adminController = AdminController(adminRepository);

  apiClient.onUnauthorized = (uri) {
    final path = uri.path;
    if (path.startsWith('/api/account/')) {
      accountController.expireSession();
    } else if (path.startsWith('/api/admin/') ||
        path == '/api/auth/me' ||
        path.startsWith('/api/auth/me/') ||
        path == '/api/auth/qr/approve') {
      adminController.expireSession();
    }
  };

  runApp(
    AnimeDbApp(
      router: createRouter(
        accountController: accountController,
        adminController: adminController,
      ),
      appConfig: appConfig,
      themeController: themeController,
      inputModeController: inputModeController,
      playerPreferences: playerPreferences,
      apiClient: apiClient,
      progressStore: progressStore,
      playbackSessionController: playbackSessionController,
      accountController: accountController,
      adminController: adminController,
      accountRepository: accountRepository,
      adminRepository: adminRepository,
      getFeaturedMedia: GetFeaturedMedia(catalogRepository),
      getHomeFeed: GetHomeFeed(catalogRepository),
      getMediaPage: GetMediaPage(catalogRepository),
      getMediaDetail: GetMediaDetail(mediaDetailRepository),
      getSeason: GetSeason(mediaDetailRepository),
      buildMoviePlayback: BuildMoviePlayback(mediaDetailRepository),
      buildEpisodePlayback: BuildEpisodePlayback(mediaDetailRepository),
    ),
  );

  // Restaura las sesiones en segundo plano sin retrasar el primer frame.
  accountController.restore();
  adminController.restore();
}
