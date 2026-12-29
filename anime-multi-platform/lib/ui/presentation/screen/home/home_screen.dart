import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/domain/media_enums.dart';
import 'package:anime_multi_platform/shared/widgets/app_state_views.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/home/home_bloc.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/home/home_event.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/home/home_state.dart';
import 'package:anime_multi_platform/ui/presentation/widgets/catalog/catalog_shortcuts.dart';
import 'package:anime_multi_platform/ui/presentation/widgets/catalog/featured_carousel.dart';
import 'package:anime_multi_platform/ui/presentation/widgets/catalog/home_continue_watching_section.dart';
import 'package:anime_multi_platform/ui/presentation/widgets/catalog/home_skeleton.dart';
import 'package:anime_multi_platform/ui/presentation/widgets/catalog/latest_episodes_row.dart';
import 'package:anime_multi_platform/ui/presentation/widgets/catalog/latest_seasons_row.dart';
import 'package:anime_multi_platform/ui/presentation/widgets/catalog/upcoming_releases_row.dart';
import 'package:anime_multi_platform/ui/presentation/widgets/media/media_row.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.onOpenCatalog,
    required this.onSearch,
  });

  final OpenCatalogCallback onOpenCatalog;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HomeBloc, HomeState>(
      builder: (context, state) {
        return SafeArea(
          bottom: false,
          child: Column(
            children: [
              _HomeHeader(
                onSearch: onSearch,
                onRefresh: () =>
                    context.read<HomeBloc>().add(const HomeRefreshed()),
              ),
              Expanded(
                child: switch (state.status) {
                  HomeStatus.initial ||
                  HomeStatus.loading => const HomeSkeleton(),
                  HomeStatus.failure => AppErrorView(
                    message: state.error ?? 'No se pudo cargar el catálogo.',
                    onRetry: () =>
                        context.read<HomeBloc>().add(const HomeRefreshed()),
                  ),
                  HomeStatus.success => _HomeContent(
                    state: state,
                    onOpenCatalog: onOpenCatalog,
                  ),
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.onSearch, required this.onRefresh});

  final VoidCallback onSearch;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final palette = context.palette;

    return Padding(
      padding: EdgeInsets.fromLTRB(wide ? 40 : 18, 8, wide ? 32 : 6, 4),
      child: Row(
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'ANIME',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: wide ? 24 : 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.4,
                  ),
                ),
                TextSpan(
                  text: 'DB',
                  style: TextStyle(
                    color: palette.accent,
                    fontSize: wide ? 24 : 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.4,
                  ),
                ),
              ],
            ),
          ),
          if (wide) ...[
            const SizedBox(width: 28),
            const _NavPill(label: 'Inicio', selected: true),
          ],
          const Spacer(),
          IconButton(
            onPressed: onSearch,
            tooltip: 'Buscar en el catálogo',
            color: palette.textPrimary,
            icon: const Icon(Icons.search),
          ),
          IconButton(
            onPressed: onRefresh,
            tooltip: 'Actualizar',
            color: palette.textPrimary,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
    );
  }
}

class _NavPill extends StatelessWidget {
  const _NavPill({required this.label, this.selected = false});

  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: Text(
        label,
        style: TextStyle(
          color: selected ? palette.textPrimary : palette.textSecondary,
          fontSize: 14,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
        ),
      ),
    );
  }
}

class _HomeContent extends StatelessWidget {
  const _HomeContent({required this.state, required this.onOpenCatalog});

  final HomeState state;
  final OpenCatalogCallback onOpenCatalog;

  SliverToBoxAdapter _section(Widget child) {
    return SliverToBoxAdapter(
      child: Padding(padding: const EdgeInsets.only(bottom: 30), child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!state.hasContent) {
      return AppEmptyView(
        message: 'Todavía no hay títulos publicados en el catálogo.',
        icon: Icons.video_library_outlined,
        onAction: () => onOpenCatalog(),
        actionLabel: 'Abrir catálogo',
      );
    }

    final feed = state.feed;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final horizontal = wide ? 40.0 : 18.0;

    return RefreshIndicator(
      color: context.palette.accent,
      backgroundColor: context.palette.surface,
      onRefresh: () async {
        context.read<HomeBloc>().add(const HomeRefreshed());
        await Future<void>.delayed(const Duration(milliseconds: 700));
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (state.featured.isNotEmpty)
            SliverToBoxAdapter(child: FeaturedCarousel(items: state.featured)),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(horizontal, 20, horizontal, 0),
              child: CatalogShortcuts(
                stats: feed.stats,
                onOpenCatalog: onOpenCatalog,
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 26)),
          const SliverToBoxAdapter(child: HomeContinueWatchingSection()),
          if (feed.latestEpisodes.isNotEmpty)
            _section(LatestEpisodesRow(items: feed.latestEpisodes)),
          if (feed.latestSeasons.isNotEmpty)
            _section(LatestSeasonsRow(items: feed.latestSeasons)),
          if (feed.upcoming.isNotEmpty)
            _section(UpcomingReleasesRow(items: feed.upcoming)),
          if (feed.recent.isNotEmpty)
            _section(
              MediaRow(
                title: 'Recién llegados',
                subtitle: 'Títulos nuevos incorporados al catálogo.',
                items: feed.recent,
                actionLabel: 'Explorar catálogo',
                onAction: () => onOpenCatalog(),
              ),
            ),
          if (state.anime.isNotEmpty)
            _section(
              MediaRow(
                title: 'Anime',
                subtitle:
                    'Series, películas y especiales de animación japonesa.',
                items: state.anime,
                actionLabel: 'Ver todo',
                onAction: () => onOpenCatalog(category: MediaCategory.anime),
              ),
            ),
          if (state.movies.isNotEmpty)
            _section(
              MediaRow(
                title: 'Películas',
                subtitle: 'Largometrajes para una sesión de cine.',
                items: state.movies,
                actionLabel: 'Ver todo',
                onAction: () => onOpenCatalog(format: MediaFormat.movie),
              ),
            ),
          if (state.series.isNotEmpty)
            _section(
              MediaRow(
                title: 'Series y caricaturas',
                subtitle: 'Ficción de imagen real y animación occidental.',
                items: state.series,
                actionLabel: 'Ver todo',
                onAction: () => onOpenCatalog(format: MediaFormat.series),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ),
    );
  }
}
