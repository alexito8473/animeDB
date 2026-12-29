import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/domain/media_enums.dart';
import 'package:anime_multi_platform/shared/widgets/app_state_views.dart';
import 'package:anime_multi_platform/shared/widgets/remote_aware_text_field.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/catalog/catalog_bloc.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/catalog/catalog_event.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/catalog/catalog_state.dart';
import 'package:anime_multi_platform/ui/presentation/widgets/media/media_card.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key});

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  late final TextEditingController _searchController;
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _scrollController = ScrollController()..addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;

    if (_scrollController.position.extentAfter < 600) {
      context.read<CatalogBloc>().add(const CatalogNextPageRequested());
    }
  }

  // Calcula las dimensiones a partir del ancho lógico disponible.
  // No usa devicePixelRatio: MediaQuery/LayoutBuilder ya trabajan en píxeles lógicos.
  _CatalogLayout _layoutFor(double width) {
    final safeWidth = width.isFinite ? width : 800.0;

    final horizontal = (safeWidth * 0.035).clamp(16.0, 44.0).toDouble();
    final contentWidth = (safeWidth - horizontal * 2)
        .clamp(280.0, safeWidth)
        .toDouble();

    // En TV priorizamos más columnas y tarjetas más compactas.
    // Los umbrales usan ancho lógico disponible, no resolución física.
    final columns = switch (safeWidth) {
      < 520 => 2,
      < 760 => 3,
      < 1000 => 4,
      < 1280 => 5,
      < 1580 => 6,
      < 1900 => 7,
      _ => 8,
    };

    const crossGap = 12.0;
    const mainGap = 16.0;
    final gapsWidth = crossGap * (columns - 1);
    final tileWidth = ((contentWidth - gapsWidth) / columns)
        .clamp(112.0, 184.0)
        .toDouble();

    // Altura reducida para que el MediaCard no ocupe tanto espacio vertical.
    final tileHeight = (tileWidth * 1.8).clamp(205.0, 320.0).toDouble();
    final scale = (safeWidth / 1200).clamp(0.78, 1.0).toDouble();

    return _CatalogLayout(
      horizontal: horizontal,
      tileWidth: tileWidth,
      tileHeight: tileHeight,
      crossGap: crossGap,
      mainGap: mainGap,
      titleSize: (28 * scale).clamp(22.0, 32.0).toDouble(),
      topPadding: (18 * scale).clamp(12.0, 22.0).toDouble(),
      headerGap: (12 * scale).clamp(8.0, 16.0).toDouble(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CatalogBloc, CatalogState>(
      builder: (context, state) {
        return SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final layout = _layoutFor(constraints.maxWidth);

              return Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      layout.horizontal,
                      layout.topPadding,
                      layout.horizontal,
                      2,
                    ),
                    child: _CatalogHeader(
                      state: state,
                      searchController: _searchController,
                      titleSize: layout.titleSize,
                      spacing: layout.headerGap,
                      onQueryChanged: (value) {
                        context.read<CatalogBloc>().add(
                          CatalogQueryChanged(value),
                        );
                      },
                      onClearQuery: () {
                        _searchController.clear();
                        context.read<CatalogBloc>().add(
                          const CatalogQueryChanged(''),
                        );
                      },
                      onFormatChanged: (format) {
                        context.read<CatalogBloc>().add(
                          CatalogFormatChanged(format),
                        );
                      },
                      onCategoryChanged: (category) {
                        context.read<CatalogBloc>().add(
                          CatalogCategoryChanged(category),
                        );
                      },
                      onResetFilters: () {
                        context.read<CatalogBloc>().add(
                          const CatalogFiltersChanged(),
                        );
                      },
                      onSortChanged: (sort) {
                        context.read<CatalogBloc>().add(
                          CatalogSortChanged(sort),
                        );
                      },
                    ),
                  ),
                  Expanded(child: _buildContent(context, state, layout)),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildContent(
    BuildContext context,
    CatalogState state,
    _CatalogLayout layout,
  ) {
    return switch (state.status) {
      CatalogStatus.initial || CatalogStatus.loading => const AppLoadingView(
        message: 'Cargando catálogo…',
      ),
      CatalogStatus.failure => AppErrorView(
        message: state.error ?? 'No se pudo cargar el catálogo.',
        onRetry: () =>
            context.read<CatalogBloc>().add(const CatalogReloadRequested()),
      ),
      CatalogStatus.success =>
        state.items.isEmpty
            ? AppEmptyView(
                message: state.query.trim().isEmpty
                    ? 'No hay títulos en esta selección.'
                    : 'No se encontraron resultados para “${state.query.trim()}”.',
                actionLabel: state.query.trim().isEmpty
                    ? null
                    : 'Limpiar búsqueda',
                onAction: state.query.trim().isEmpty
                    ? null
                    : () {
                        _searchController.clear();
                        context.read<CatalogBloc>().add(
                          const CatalogQueryChanged(''),
                        );
                      },
              )
            : CustomScrollView(
                controller: _scrollController,
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      layout.horizontal,
                      10,
                      layout.horizontal,
                      0,
                    ),
                    sliver: SliverGrid.builder(
                      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: layout.tileWidth,
                        mainAxisExtent: layout.tileHeight,
                        crossAxisSpacing: layout.crossGap,
                        mainAxisSpacing: layout.mainGap,
                      ),
                      itemCount: state.items.length,
                      itemBuilder: (context, index) {
                        return MediaCard(media: state.items[index]);
                      },
                    ),
                  ),
                  if (state.isLoadingMore)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 22),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: context.palette.accent,
                          ),
                        ),
                      ),
                    ),
                  if (state.loadMoreError != null)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Column(
                          children: [
                            Text(
                              state.loadMoreError!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: context.palette.textSecondary,
                              ),
                            ),
                            TextButton(
                              onPressed: () => context.read<CatalogBloc>().add(
                                const CatalogNextPageRequested(),
                              ),
                              child: const Text('Reintentar'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SliverToBoxAdapter(child: SizedBox(height: 28)),
                ],
              ),
    };
  }
}

class _CatalogLayout {
  const _CatalogLayout({
    required this.horizontal,
    required this.tileWidth,
    required this.tileHeight,
    required this.crossGap,
    required this.mainGap,
    required this.titleSize,
    required this.topPadding,
    required this.headerGap,
  });

  final double horizontal;
  final double tileWidth;
  final double tileHeight;
  final double crossGap;
  final double mainGap;
  final double titleSize;
  final double topPadding;
  final double headerGap;
}

class _CatalogHeader extends StatelessWidget {
  const _CatalogHeader({
    required this.state,
    required this.searchController,
    required this.titleSize,
    required this.spacing,
    required this.onQueryChanged,
    required this.onClearQuery,
    required this.onFormatChanged,
    required this.onCategoryChanged,
    required this.onResetFilters,
    required this.onSortChanged,
  });

  final CatalogState state;
  final TextEditingController searchController;
  final double titleSize;
  final double spacing;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onClearQuery;
  final ValueChanged<MediaFormat?> onFormatChanged;
  final ValueChanged<MediaCategory?> onCategoryChanged;
  final VoidCallback onResetFilters;
  final ValueChanged<String> onSortChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Catálogo',
              style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: titleSize,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
            SizedBox(width: spacing),
            if (state.status == CatalogStatus.success)
              Text(
                '${state.totalElements} títulos',
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: (titleSize * 0.46).clamp(11.0, 15.0).toDouble(),
                ),
              ),
            const Spacer(),
            PopupMenuButton<String>(
              tooltip: 'Ordenar',
              initialValue: state.sort,
              onSelected: onSortChanged,
              icon: const Icon(Icons.sort),
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'title,asc', child: Text('Título (A-Z)')),
                PopupMenuItem(value: 'title,desc', child: Text('Título (Z-A)')),
                PopupMenuItem(
                  value: 'releaseYear,desc',
                  child: Text('Más recientes'),
                ),
              ],
            ),
          ],
        ),
        SizedBox(height: spacing),
        RemoteAwareTextField(
          controller: searchController,
          onChanged: onQueryChanged,
          textInputAction: TextInputAction.search,
          keyboardTitle: 'Buscar en el catálogo',
          style: TextStyle(
            color: context.palette.textPrimary,
            fontSize: (titleSize * 0.52).clamp(13.0, 17.0).toDouble(),
          ),
          decoration: InputDecoration(
            hintText: 'Buscar series y películas…',
            hintStyle: TextStyle(
              color: context.palette.textSecondary,
              fontSize: (titleSize * 0.52).clamp(13.0, 17.0).toDouble(),
            ),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: searchController.text.isEmpty
                ? null
                : IconButton(
                    onPressed: onClearQuery,
                    tooltip: 'Limpiar',
                    icon: const Icon(Icons.close),
                  ),
            filled: true,
            fillColor: context.palette.surface,
            contentPadding: EdgeInsets.symmetric(
              horizontal: spacing + 4,
              vertical: (spacing + 2).clamp(10.0, 18.0).toDouble(),
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: context.palette.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: context.palette.accent),
            ),
          ),
        ),
        SizedBox(height: spacing),
        Wrap(
          spacing: (spacing * 0.65).clamp(6.0, 10.0).toDouble(),
          runSpacing: (spacing * 0.65).clamp(6.0, 10.0).toDouble(),
          children: [
            ChoiceChip(
              label: const Text('Todo'),
              selected: state.format == null && state.category == null,
              onSelected: (_) => onResetFilters(),
            ),
            ChoiceChip(
              label: const Text('Anime'),
              selected: state.category == MediaCategory.anime,
              onSelected: (_) => onCategoryChanged(
                state.category == MediaCategory.anime
                    ? null
                    : MediaCategory.anime,
              ),
            ),
            ChoiceChip(
              label: const Text('Series'),
              selected: state.format == MediaFormat.series,
              onSelected: (_) => onFormatChanged(
                state.format == MediaFormat.series ? null : MediaFormat.series,
              ),
            ),
            ChoiceChip(
              label: const Text('Películas'),
              selected: state.format == MediaFormat.movie,
              onSelected: (_) => onFormatChanged(
                state.format == MediaFormat.movie ? null : MediaFormat.movie,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
