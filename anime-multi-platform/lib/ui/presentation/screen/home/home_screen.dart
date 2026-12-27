import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/domain/media_enums.dart';
import 'package:anime_multi_platform/shared/widgets/app_state_views.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/home/home_bloc.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/home/home_event.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/home/home_state.dart';
import 'package:anime_multi_platform/ui/presentation/widgets/catalog/featured_carousel.dart';
import 'package:anime_multi_platform/ui/presentation/widgets/media/media_row.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.onOpenCatalog,
    required this.onSearch,
  });

  final ValueChanged<MediaFormat?> onOpenCatalog;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HomeBloc, HomeState>(
      builder: (context, state) {
        final wide = MediaQuery.sizeOf(context).width >= 900;
        final horizontal = wide ? 40.0 : 18.0;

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
                  HomeStatus.loading => const AppLoadingView(),
                  HomeStatus.failure => AppErrorView(
                    message: state.error ?? 'No se pudo cargar el catálogo.',
                    onRetry: () =>
                        context.read<HomeBloc>().add(const HomeRefreshed()),
                  ),
                  HomeStatus.success => _HomeContent(
                    state: state,
                    horizontal: horizontal,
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
  const _HomeContent({
    required this.state,
    required this.horizontal,
    required this.onOpenCatalog,
  });

  final HomeState state;
  final double horizontal;
  final ValueChanged<MediaFormat?> onOpenCatalog;

  @override
  Widget build(BuildContext context) {
    if (!state.hasContent) {
      return AppEmptyView(
        message: 'Todavía no hay títulos publicados en el catálogo.',
        icon: Icons.video_library_outlined,
        onAction: () => onOpenCatalog(null),
        actionLabel: 'Abrir catálogo',
      );
    }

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
            SliverToBoxAdapter(
              child: FeaturedCarousel(items: state.featured),
            ),
          if (state.series.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(horizontal, 14, horizontal, 2),
                child: MediaRow(
                  title: 'Series',
                  items: state.series,
                  actionLabel: 'Ver todo',
                  onAction: () => onOpenCatalog(MediaFormat.series),
                ),
              ),
            ),
          if (state.movies.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(horizontal, 12, horizontal, 2),
                child: MediaRow(
                  title: 'Películas',
                  items: state.movies,
                  actionLabel: 'Ver todo',
                  onAction: () => onOpenCatalog(MediaFormat.movie),
                ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 28)),
        ],
      ),
    );
  }
}
