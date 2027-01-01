import 'package:anime_multi_platform/app/account/account_controller.dart';
import 'package:anime_multi_platform/app/admin/admin_controller.dart';
import 'package:anime_multi_platform/app/input/input_mode_controller.dart';
import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/domain/media_enums.dart';
import 'package:anime_multi_platform/shared/widgets/section_header.dart';
import 'package:anime_multi_platform/ui/data/models/account/account_models.dart';
import 'package:anime_multi_platform/ui/data/models/admin/admin_models.dart';
import 'package:anime_multi_platform/ui/data/models/catalog/catalog_models.dart';
import 'package:anime_multi_platform/ui/data/models/qr/qr_login_models.dart';
import 'package:anime_multi_platform/ui/data/repositories/account/account_repository.dart';
import 'package:anime_multi_platform/ui/data/repositories/admin/admin_repository.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/home_feed.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/media_summary.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_featured_media.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_home_feed.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_media_page.dart';
import 'package:anime_multi_platform/ui/presentation/page/home/home_page.dart';
import 'package:anime_multi_platform/ui/presentation/screen/account/account_dashboard_screen.dart';
import 'package:anime_multi_platform/ui/presentation/screen/account/account_login_screen.dart';
import 'package:anime_multi_platform/ui/presentation/screen/admin/admin_login_screen.dart';
import 'package:anime_multi_platform/ui/presentation/screen/admin/admin_panel_screen.dart';
import 'package:anime_multi_platform/ui/presentation/screen/catalog/catalog_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockGetFeaturedMedia extends Mock implements GetFeaturedMedia {}

class _MockGetHomeFeed extends Mock implements GetHomeFeed {}

class _MockGetMediaPage extends Mock implements GetMediaPage {}

class _MockAccountRepository extends Mock implements AccountRepository {}

class _MockAdminRepository extends Mock implements AdminRepository {}

void main() {
  late _MockGetFeaturedMedia getFeaturedMedia;
  late _MockGetHomeFeed getHomeFeed;
  late _MockGetMediaPage getMediaPage;
  late _MockAccountRepository accountRepository;
  late _MockAdminRepository adminRepository;
  late InputModeController inputModeController;

  const accountSession = AccountSession(
    id: 1,
    email: 'ana@example.com',
    name: 'Ana',
  );
  const adminSession = AdminSession(
    id: 1,
    username: 'admin',
    email: 'admin@example.com',
    displayName: 'Admin',
    roleCode: 'ADMIN',
    roleName: 'Administrador',
    roleLevel: 50,
    permissions: {},
    mustChangePassword: false,
  );
  const adminBootstrap = AdminBootstrapStatus(
    superAdminExists: true,
    primaryRegistered: true,
    primaryRegistrationOpen: false,
  );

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
    items: [series],
    page: 0,
    totalPages: 1,
    totalElements: 1,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      InputModeController.storageKey: InputMode.typing.name,
    });
    final preferences = await SharedPreferences.getInstance();
    inputModeController = InputModeController(preferences);
    getFeaturedMedia = _MockGetFeaturedMedia();
    getHomeFeed = _MockGetHomeFeed();
    getMediaPage = _MockGetMediaPage();
    accountRepository = _MockAccountRepository();
    adminRepository = _MockAdminRepository();

    when(
      () => accountRepository.summary(),
    ).thenAnswer(
      (_) async => const AccountSummary(
        accountId: 1,
        favorites: 0,
        mediaRatings: 0,
        episodesCompleted: 0,
        inProgress: 0,
        name: 'Ana',
        email: 'ana@example.com',
      ),
    );
    when(
      () => accountRepository.continueWatching(limit: 12),
    ).thenAnswer((_) async => const <WatchProgress>[]);
    when(
      () => accountRepository.history(limit: 30),
    ).thenAnswer((_) async => const <WatchProgress>[]);
    when(
      () => accountRepository.ratings(),
    ).thenAnswer((_) async => const <RatedMedia>[]);
    when(
      () => accountRepository.recommendations(limit: 18),
    ).thenAnswer((_) async => const <Recommendation>[]);
    when(
      () => accountRepository.favorites(),
    ).thenAnswer((_) async => const <MediaSummaryModel>[]);

    when(
      () => getFeaturedMedia(limit: 6),
    ).thenAnswer((_) async => [series]);
    when(() => getHomeFeed(limit: 12)).thenAnswer(
      (_) async => const HomeFeed(
        recent: [series],
        stats: CatalogStats(
          total: 1,
          anime: 1,
          series: 0,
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
    when(
      () => getMediaPage(
        query: '',
        format: null,
        category: null,
        page: 0,
        size: 24,
        sort: 'title,asc',
      ),
    ).thenAnswer((_) async => catalogPage);
    when(
      () => getMediaPage(
        query: '',
        format: MediaFormat.series,
        category: null,
        page: 0,
        size: 24,
        sort: 'title,asc',
      ),
    ).thenAnswer((_) async => catalogPage);
    when(
      () => getMediaPage(
        query: '',
        format: MediaFormat.movie,
        category: null,
        page: 0,
        size: 24,
        sort: 'title,asc',
      ),
    ).thenAnswer((_) async => catalogPage);
    when(
      () => getMediaPage(
        query: '',
        format: null,
        category: MediaCategory.anime,
        page: 0,
        size: 24,
        sort: 'title,asc',
      ),
    ).thenAnswer((_) async => catalogPage);
  });

  Future<void> pumpShell(
    WidgetTester tester, {
    int initialTab = 0,
    AccountController? accountController,
    AdminController? adminController,
  }) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<InputModeController>.value(
            value: inputModeController,
          ),
          ChangeNotifierProvider<AccountController>.value(
            value: accountController ?? AccountController(accountRepository),
          ),
          ChangeNotifierProvider<AdminController>.value(
            value: adminController ?? AdminController(adminRepository),
          ),
          Provider<AccountRepository>.value(value: accountRepository),
          Provider<AdminRepository>.value(value: adminRepository),
          RepositoryProvider<GetFeaturedMedia>.value(value: getFeaturedMedia),
          RepositoryProvider<GetHomeFeed>.value(value: getHomeFeed),
          RepositoryProvider<GetMediaPage>.value(value: getMediaPage),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: HomePage(initialTab: initialTab),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('mantiene los screens y sus BLoCs al cambiar de pestaña', (
    tester,
  ) async {
    await pumpShell(tester);

    await tester.scrollUntilVisible(
      find.text('Recién llegados'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Recién llegados'), findsOneWidget);
    expect(find.text('Serie de prueba'), findsWidgets);

    await tester.tap(find.byIcon(Icons.explore_outlined));
    await tester.pumpAndSettle();

    expect(find.byType(CatalogScreen), findsOneWidget);

    await tester.tap(find.byIcon(Icons.home_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Recién llegados'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.explore_outlined));
    await tester.pumpAndSettle();

    // Al volver al catálogo no se recrea el BLoC ni se repite la petición.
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
    verify(() => getFeaturedMedia(limit: 6)).called(1);
  });

  testWidgets('abre el catálogo con el formato elegido en Inicio', (
    tester,
  ) async {
    await pumpShell(tester);

    await tester.scrollUntilVisible(
      find.text('Series y caricaturas'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    final header = find.ancestor(
      of: find.text('Series y caricaturas'),
      matching: find.byType(SectionHeader),
    );
    await tester.tap(
      find.descendant(of: header, matching: find.text('Ver todo')),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CatalogScreen), findsOneWidget);
    verify(
      () => getMediaPage(
        query: '',
        format: MediaFormat.series,
        category: null,
        page: 0,
        size: 24,
        sort: 'title,asc',
      ),
    ).called(1);
  });

  testWidgets('abre el catálogo filtrado por Anime desde los atajos', (
    tester,
  ) async {
    await pumpShell(tester);

    final animeShortcut = find.text('Anime').first;
    await tester.ensureVisible(animeShortcut);
    await tester.pumpAndSettle();
    await tester.tap(animeShortcut);
    await tester.pumpAndSettle();

    expect(find.byType(CatalogScreen), findsOneWidget);
    verify(
      () => getMediaPage(
        query: '',
        format: null,
        category: MediaCategory.anime,
        page: 0,
        size: 24,
        sort: 'title,asc',
      ),
    ).called(1);
  });

  testWidgets('el login de usuario se resuelve dentro de la pestaña Cuenta', (
    tester,
  ) async {
    final accountController = AccountController(accountRepository);
    when(() => accountRepository.me()).thenAnswer((_) async => null);
    when(
      () => accountRepository.login(
        email: 'ana@example.com',
        password: 'secreto',
        rememberMe: true,
      ),
    ).thenAnswer((_) async => accountSession);
    await accountController.restore();

    await pumpShell(
      tester,
      initialTab: 2,
      accountController: accountController,
    );

    expect(find.byType(HomePage), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      2,
    );
    expect(find.byType(AccountLoginScreen), findsOneWidget);
    expect(tester.widget<AccountLoginScreen>(
      find.byType(AccountLoginScreen),
    ).embedded, isTrue);
    expect(find.byType(AccountDashboardScreen), findsNothing);

    final fields = find.descendant(
      of: find.byType(AccountLoginScreen),
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.at(0), 'ana@example.com');
    await tester.enterText(fields.at(1), 'secreto');
    await tester.ensureVisible(find.text('Entrar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();

    expect(accountController.isAuthenticated, isTrue);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(AccountLoginScreen), findsNothing);
    expect(find.byType(AccountDashboardScreen), findsOneWidget);
    expect(
      tester.widget<AccountDashboardScreen>(
        find.byType(AccountDashboardScreen),
      ).embedded,
      isTrue,
    );
  });

  testWidgets('el login de administración se resuelve en la pestaña Admin', (
    tester,
  ) async {
    final adminController = AdminController(adminRepository);
    when(() => adminRepository.me()).thenAnswer((_) async => null);
    when(
      () => adminRepository.bootstrapStatus(),
    ).thenAnswer((_) async => adminBootstrap);
    when(
      () => adminRepository.login(
        username: 'admin',
        password: 'clave',
        rememberMe: true,
      ),
    ).thenAnswer((_) async => adminSession);
    await adminController.restore();

    await pumpShell(tester, initialTab: 3, adminController: adminController);

    expect(find.byType(HomePage), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      3,
    );
    expect(find.byType(AdminLoginScreen), findsOneWidget);
    expect(
      tester.widget<AdminLoginScreen>(find.byType(AdminLoginScreen)).embedded,
      isTrue,
    );
    expect(find.byType(AdminPanelScreen), findsNothing);

    final fields = find.descendant(
      of: find.byType(AdminLoginScreen),
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.at(0), 'admin');
    await tester.enterText(fields.at(1), 'clave');
    await tester.ensureVisible(find.text('Entrar al panel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Entrar al panel'));
    await tester.pumpAndSettle();

    expect(adminController.isAuthenticated, isTrue);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(AdminLoginScreen), findsNothing);
    expect(find.byType(AdminPanelScreen), findsOneWidget);
    expect(
      tester.widget<AdminPanelScreen>(find.byType(AdminPanelScreen)).embedded,
      isTrue,
    );
    expect(find.text('Resumen'), findsWidgets);
  });

  testWidgets('el login QR de usuario completa la sesión en la pestaña Cuenta', (
    tester,
  ) async {
    final code = List.filled(64, 'f').join();
    final ticket = QrLoginTicket(
      ticket: 'ticket-cuenta',
      claimToken: 'claim-cuenta',
      qrData: 'animedb://auth/qr?type=account&code=$code',
      expiresAt: DateTime.now().add(const Duration(minutes: 2)),
      pollInterval: const Duration(milliseconds: 100),
    );
    final accountController = AccountController(accountRepository);
    when(() => accountRepository.me()).thenAnswer((_) async => null);
    when(
      () => accountRepository.startQrLogin(rememberMe: true),
    ).thenAnswer((_) async => ticket);
    when(() => accountRepository.pollQrLogin(ticket)).thenAnswer(
      (_) async => const QrLoginPollResponse<AccountSession>(
        status: QrLoginStatus.confirmed,
        session: accountSession,
      ),
    );
    await accountController.restore();

    await pumpShell(
      tester,
      initialTab: 2,
      accountController: accountController,
    );

    final qrButton = find.text('Iniciar sesión con QR');
    await tester.ensureVisible(qrButton);
    await tester.pumpAndSettle();
    await tester.tap(qrButton);
    await tester.pumpAndSettle();

    expect(accountController.isAuthenticated, isTrue);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(AccountLoginScreen), findsNothing);
    expect(find.byType(AccountDashboardScreen), findsOneWidget);
    verify(() => accountRepository.startQrLogin(rememberMe: true)).called(1);
    verify(() => accountRepository.pollQrLogin(ticket)).called(1);
  });

  testWidgets('el login QR de admin completa la sesión en la pestaña Admin', (
    tester,
  ) async {
    final code = List.filled(64, '1').join();
    final ticket = QrLoginTicket(
      ticket: 'ticket-admin',
      claimToken: 'claim-admin',
      qrData: 'animedb://auth/qr?type=admin&code=$code',
      expiresAt: DateTime.now().add(const Duration(minutes: 2)),
      pollInterval: const Duration(milliseconds: 100),
    );
    final adminController = AdminController(adminRepository);
    when(() => adminRepository.me()).thenAnswer((_) async => null);
    when(
      () => adminRepository.bootstrapStatus(),
    ).thenAnswer((_) async => adminBootstrap);
    when(
      () => adminRepository.startQrLogin(rememberMe: true),
    ).thenAnswer((_) async => ticket);
    when(() => adminRepository.pollQrLogin(ticket)).thenAnswer(
      (_) async => const QrLoginPollResponse<AdminSession>(
        status: QrLoginStatus.confirmed,
        session: adminSession,
      ),
    );
    await adminController.restore();

    await pumpShell(
      tester,
      initialTab: 3,
      adminController: adminController,
    );

    final qrButton = find.text('Iniciar sesión con QR');
    await tester.ensureVisible(qrButton);
    await tester.pumpAndSettle();
    await tester.tap(qrButton);
    await tester.pumpAndSettle();

    expect(adminController.isAuthenticated, isTrue);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(AdminLoginScreen), findsNothing);
    expect(find.byType(AdminPanelScreen), findsOneWidget);
    verify(() => adminRepository.startQrLogin(rememberMe: true)).called(1);
    verify(() => adminRepository.pollQrLogin(ticket)).called(1);
  });

  testWidgets('los paneles de usuario y admin conviven en el mismo Home', (
    tester,
  ) async {
    final accountController = AccountController(accountRepository);
    final adminController = AdminController(adminRepository);
    when(() => accountRepository.me()).thenAnswer((_) async => accountSession);
    when(() => adminRepository.me()).thenAnswer((_) async => adminSession);
    when(
      () => adminRepository.bootstrapStatus(),
    ).thenAnswer((_) async => adminBootstrap);
    await accountController.restore();
    await adminController.restore();

    await pumpShell(
      tester,
      initialTab: 2,
      accountController: accountController,
      adminController: adminController,
    );

    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(AccountDashboardScreen), findsOneWidget);
    expect(find.byType(AdminPanelScreen), findsNothing);

    await tester.tap(find.byIcon(Icons.admin_panel_settings_outlined));
    await tester.pumpAndSettle();

    expect(find.byType(HomePage), findsOneWidget);
    expect(
      find.byType(AccountDashboardScreen, skipOffstage: false),
      findsOneWidget,
    );
    expect(find.byType(AdminPanelScreen), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      3,
    );
  });
}
