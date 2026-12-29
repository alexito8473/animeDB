import 'package:anime_multi_platform/shared/domain/media_enums.dart';
import 'package:anime_multi_platform/shared/widgets/app_scaffold.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_featured_media.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_home_feed.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_media_page.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/catalog/catalog_bloc.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/catalog/catalog_event.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/home/home_bloc.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/home/home_event.dart';
import 'package:anime_multi_platform/ui/presentation/screen/catalog/catalog_screen.dart';
import 'package:anime_multi_platform/ui/presentation/screen/home/home_screen.dart';
import 'package:anime_multi_platform/ui/presentation/screen/setting/settings_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Única page de la navegación principal.
///
/// Mantiene vivos los BLoCs y los screens de Inicio, Catálogo y Ajustes para
/// que cambiar de pestaña no recree estado ni vuelva a pedir datos al servidor.
/// «Cuenta» y «Administración» son entradas independientes que abren sus
/// propias rutas sin alterar la pestaña activa de la aplicación.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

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
  }

  @override
  void dispose() {
    _homeBloc.close();
    _catalogBloc.close();
    super.dispose();
  }

  void _selectTab(int index) {
    if (index == 2) {
      context.push('/account');
      return;
    }
    if (index == 3) {
      context.push('/admin');
      return;
    }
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
              const SizedBox.shrink(),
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
