import 'package:anime_multi_platform/ui/data/repositories/account/account_repository.dart';
import 'package:anime_multi_platform/ui/data/repositories/admin/admin_repository.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_featured_media.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_home_feed.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_media_detail.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_media_page.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_season.dart';
import 'package:anime_multi_platform/ui/domain/usecases/player/build_episode_playback.dart';
import 'package:anime_multi_platform/ui/domain/usecases/player/build_movie_playback.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/config/app_config.dart';
import '../core/network/api_client.dart';
import '../core/storage/playback_progress_store.dart';
import '../shared/player/data/player_preferences.dart';
import '../shared/player/presentation/mini_player.dart';
import '../shared/player/presentation/playback_session.dart';
import 'account/account_controller.dart';
import 'admin/admin_controller.dart';
import 'app_scroll_behavior.dart';
import 'input/input_mode_controller.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';

class AnimeDbApp extends StatelessWidget {
  const AnimeDbApp({
    super.key,
    required this.router,
    required this.appConfig,
    required this.themeController,
    required this.inputModeController,
    required this.playerPreferences,
    required this.apiClient,
    required this.progressStore,
    required this.playbackSessionController,
    required this.accountController,
    required this.adminController,
    required this.accountRepository,
    required this.adminRepository,
    required this.getFeaturedMedia,
    required this.getHomeFeed,
    required this.getMediaPage,
    required this.getMediaDetail,
    required this.getSeason,
    required this.buildMoviePlayback,
    required this.buildEpisodePlayback,
  });

  final GoRouter router;
  final AppConfig appConfig;
  final ThemeController themeController;
  final InputModeController inputModeController;
  final PlayerPreferences playerPreferences;
  final ApiClient apiClient;
  final PlaybackProgressStore progressStore;
  final PlaybackSessionController playbackSessionController;
  final AccountController accountController;
  final AdminController adminController;
  final AccountRepository accountRepository;
  final AdminRepository adminRepository;
  final GetFeaturedMedia getFeaturedMedia;
  final GetHomeFeed getHomeFeed;
  final GetMediaPage getMediaPage;
  final GetMediaDetail getMediaDetail;
  final GetSeason getSeason;
  final BuildMoviePlayback buildMoviePlayback;
  final BuildEpisodePlayback buildEpisodePlayback;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AppConfig>.value(value: appConfig),
        ChangeNotifierProvider<ThemeController>.value(value: themeController),
        ChangeNotifierProvider<InputModeController>.value(
          value: inputModeController,
        ),
        ChangeNotifierProvider<PlayerPreferences>.value(
          value: playerPreferences,
        ),
        ChangeNotifierProvider<PlaybackSessionController>.value(
          value: playbackSessionController,
        ),
        ChangeNotifierProvider<AccountController>.value(
          value: accountController,
        ),
        ChangeNotifierProvider<AdminController>.value(value: adminController),
        RepositoryProvider<ApiClient>.value(value: apiClient),
        RepositoryProvider<PlaybackProgressStore>.value(value: progressStore),
        RepositoryProvider<AccountRepository>.value(value: accountRepository),
        RepositoryProvider<AdminRepository>.value(value: adminRepository),
        RepositoryProvider<GetFeaturedMedia>.value(value: getFeaturedMedia),
        RepositoryProvider<GetHomeFeed>.value(value: getHomeFeed),
        RepositoryProvider<GetMediaPage>.value(value: getMediaPage),
        RepositoryProvider<GetMediaDetail>.value(value: getMediaDetail),
        RepositoryProvider<GetSeason>.value(value: getSeason),
        RepositoryProvider<BuildMoviePlayback>.value(value: buildMoviePlayback),
        RepositoryProvider<BuildEpisodePlayback>.value(
          value: buildEpisodePlayback,
        ),
      ],
      child: Consumer<ThemeController>(
        builder: (context, themeController, _) {
          return MaterialApp.router(
            title: 'AnimeDB',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: themeController.mode,
            themeAnimationDuration: const Duration(milliseconds: 250),
            themeAnimationCurve: Curves.easeOutCubic,
            scrollBehavior: const AppScrollBehavior(),
            routerConfig: router,
            builder: (context, child) {
              return Stack(
                children: [
                  child ?? const SizedBox.shrink(),
                  MiniPlayerOverlay(
                    controller: playbackSessionController,
                    onExpand: (location) => router.push(location),
                  ),
                ],
              );
            },
            locale: const Locale('es'),
            supportedLocales: const [Locale('es')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
          );
        },
      ),
    );
  }
}
