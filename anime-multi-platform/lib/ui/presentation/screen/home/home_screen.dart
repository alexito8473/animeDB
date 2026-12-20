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
        final horizontal = MediaQuery.sizeOf(context).width >= 900
            ? 40.0
            : 22.0;

        return SafeArea(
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

    return Padding(
      padding: EdgeInsets.fromLTRB(wide ? 40 : 22, 18, wide ? 40 : 14, 8),
      child: Row(
        children: [
          if (wide)
            Text(
              'Inicio',
              style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: 28,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            )
          else
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'ANIME',
                    style: TextStyle(
                      color: context.palette.textPrimary,
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                  TextSpan(
                    text: 'DB',
                    style: TextStyle(
                      color: context.palette.accent,
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ),
          const Spacer(),
          IconButton(
            onPressed: onSearch,
            tooltip: 'Buscar en el catálogo',
            icon: const Icon(Icons.search),
          ),
          IconButton(
            onPressed: onRefresh,
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh),
          ),
        ],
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
      onRefresh: () async {
        context.read<HomeBloc>().add(const HomeRefreshed());
        await Future<void>.delayed(const Duration(milliseconds: 700));
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (state.featured.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(horizontal, 8, horizontal, 10),
                child: FeaturedCarousel(items: state.featured),
              ),
            ),
          if (state.series.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(horizontal, 10, horizontal, 6),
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
                padding: EdgeInsets.fromLTRB(horizontal, 10, horizontal, 6),
                child: MediaRow(
                  title: 'Películas',
                  items: state.movies,
                  actionLabel: 'Ver todo',
                  onAction: () => onOpenCatalog(MediaFormat.movie),
                ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 30)),
        ],
      ),
    );
  }
}
