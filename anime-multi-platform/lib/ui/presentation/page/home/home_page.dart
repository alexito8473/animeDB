import 'package:anime_multi_platform/app/account/account_controller.dart';
import 'package:anime_multi_platform/app/admin/admin_controller.dart';
import 'package:anime_multi_platform/shared/domain/media_enums.dart';
import 'package:anime_multi_platform/shared/widgets/app_scaffold.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_featured_media.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_home_feed.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_media_page.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/catalog/catalog_bloc.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/catalog/catalog_event.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/home/home_bloc.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/home/home_event.dart';
import 'package:anime_multi_platform/ui/presentation/screen/account/account_dashboard_screen.dart';
import 'package:anime_multi_platform/ui/presentation/screen/account/account_login_screen.dart';
import 'package:anime_multi_platform/ui/presentation/screen/admin/admin_login_screen.dart';
import 'package:anime_multi_platform/ui/presentation/screen/admin/admin_panel_screen.dart';
import 'package:anime_multi_platform/ui/presentation/screen/catalog/catalog_screen.dart';
import 'package:anime_multi_platform/ui/presentation/screen/home/home_screen.dart';
import 'package:anime_multi_platform/ui/presentation/screen/setting/settings_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Única page de la navegación principal.
///
/// Mantiene vivos los BLoCs y los screens de Inicio, Catálogo, Cuenta,
/// Administración y Ajustes para que cambiar de pestaña no recree estado ni
/// vuelva a pedir datos al servidor. Cuenta y Administración muestran su
/// formulario de acceso o su panel dentro de la misma página según la sesión.
class HomePage extends StatefulWidget {
  const HomePage({super.key, this.initialTab = 0});

  /// Pestaña inicial (por ejemplo 2 para `/account` y 3 para `/admin`).
  final int initialTab;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final HomeBloc _homeBloc;
  late final CatalogBloc _catalogBloc;

  final Set<int> _visitedTabs = {0};
  int _selectedIndex = 0;
  bool _catalogStarted = false;

  @override
  void initState() {
    super.initState();
    _homeBloc = HomeBloc(
      getFeaturedMedia: context.read<GetFeaturedMedia>(),
      getMediaPage: context.read<GetMediaPage>(),
      getHomeFeed: context.read<GetHomeFeed>(),
    )..add(const HomeStarted());
    _catalogBloc = CatalogBloc(getMediaPage: context.read<GetMediaPage>());
    final initial = widget.initialTab.clamp(0, 4).toInt();
    _selectedIndex = initial;
    if (initial != 0) {
      _visitedTabs.add(initial);
    }
    if (initial == 1) {
      _startCatalog();
    }
  }

  @override
  void didUpdateWidget(covariant HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTab != oldWidget.initialTab) {
      final next = widget.initialTab.clamp(0, 4).toInt();
      if (next == 1) {
        _startCatalog();
      }
      if (next != _selectedIndex) {
        setState(() {
          _selectedIndex = next;
          _visitedTabs.add(next);
        });
      }
    }
  }

  @override
  void dispose() {
    _homeBloc.close();
    _catalogBloc.close();
    super.dispose();
  }

  void _selectTab(int index) {
    if (index == _selectedIndex) {
      return;
    }
    if (index == 1) {
      _startCatalog();
    }
    setState(() {
      _selectedIndex = index;
      _visitedTabs.add(index);
    });
  }

  void _openCatalog({MediaFormat? format, MediaCategory? category}) {
    _startCatalog(format: format, category: category, applyFilters: true);
    setState(() {
      _selectedIndex = 1;
      _visitedTabs.add(1);
    });
  }

  void _startCatalog({
    MediaFormat? format,
    MediaCategory? category,
    bool applyFilters = false,
  }) {
    if (!_catalogStarted) {
      _catalogStarted = true;
      _catalogBloc.add(
        CatalogStarted(initialFormat: format, initialCategory: category),
      );
      return;
    }
    if (!applyFilters) {
      return;
    }
    final state = _catalogBloc.state;
    if (state.format != format || state.category != category) {
      _catalogBloc.add(
        CatalogFiltersChanged(format: format, category: category),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _selectedIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop || _selectedIndex == 0) {
          return;
        }
        _selectTab(0);
      },
      child: MultiBlocProvider(
        providers: [
          BlocProvider<HomeBloc>.value(value: _homeBloc),
          BlocProvider<CatalogBloc>.value(value: _catalogBloc),
        ],
        child: AppScaffold(
          selectedIndex: _selectedIndex,
          onDestinationSelected: _selectTab,
          child: IndexedStack(
            index: _selectedIndex,
            children: [
              HomeScreen(
                onOpenCatalog: _openCatalog,
                onSearch: () => _openCatalog(),
              ),
              if (_visitedTabs.contains(1))
                const CatalogScreen()
              else
                const SizedBox.shrink(),
              if (_visitedTabs.contains(2))
                const _AccountTab()
              else
                const SizedBox.shrink(),
              if (_visitedTabs.contains(3))
                const _AdminTab()
              else
                const SizedBox.shrink(),
              if (_visitedTabs.contains(4))
                const SettingsScreen()
              else
                const SizedBox.shrink(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Contenido de la pestaña Cuenta: acceso o panel de usuario en el mismo Home.
class _AccountTab extends StatelessWidget {
  const _AccountTab();

  @override
  Widget build(BuildContext context) {
    final account = context.watch<AccountController>();
    if (account.isAuthenticated) {
      if (account.mustChangePassword) {
        return const _AuthTabLoading();
      }
      return const AccountDashboardScreen(embedded: true);
    }
    if (account.restoring) {
      return const _AuthTabLoading();
    }
    return const AccountLoginScreen(embedded: true);
  }
}

/// Contenido de la pestaña Administración: acceso o panel admin en el Home.
class _AdminTab extends StatelessWidget {
  const _AdminTab();

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminController>();
    if (admin.isAuthenticated) {
      if (admin.mustChangePassword) {
        return const _AuthTabLoading();
      }
      return const AdminPanelScreen(embedded: true);
    }
    if (admin.restoring) {
      return const _AuthTabLoading();
    }
    return const AdminLoginScreen(embedded: true);
  }
}

class _AuthTabLoading extends StatelessWidget {
  const _AuthTabLoading();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: CircularProgressIndicator(
        color: Theme.of(context).colorScheme.primary,
      ),
    );
  }
}
