import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/domain/media_enums.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/home_feed.dart';
import 'package:material_ui/material_ui.dart';

import 'home_carousel_section.dart';

/// Abre el catálogo aplicando los filtros indicados. Los filtros omitidos se
/// limpian para que el acceso rápido siempre muestre exactamente lo pedido.
typedef OpenCatalogCallback = void Function({
  MediaFormat? format,
  MediaCategory? category,
});

/// Panel de estadísticas y accesos rápidos por categoría del catálogo.
class CatalogShortcuts extends StatelessWidget {
  const CatalogShortcuts({
    super.key,
    required this.stats,
    required this.onOpenCatalog,
  });

  final CatalogStats stats;
  final OpenCatalogCallback onOpenCatalog;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final wide = MediaQuery.sizeOf(context).width >= 980;

    final shortcuts = <_ShortcutItem>[
      _ShortcutItem(
        label: 'Anime',
        icon: Icons.auto_awesome,
        count: stats.anime,
        onTap: () => onOpenCatalog(category: MediaCategory.anime),
      ),
      _ShortcutItem(
        label: 'Series',
        icon: Icons.tv_outlined,
        count: stats.series,
        onTap: () => onOpenCatalog(format: MediaFormat.series),
      ),
      _ShortcutItem(
        label: 'Películas',
        icon: Icons.local_movies_outlined,
        count: stats.movies,
        onTap: () => onOpenCatalog(format: MediaFormat.movie),
      ),
      _ShortcutItem(
        label: 'OVAs y especiales',
        icon: Icons.play_circle_outline,
        count: stats.others,
        onTap: () => onOpenCatalog(format: MediaFormat.ova),
      ),
      _ShortcutItem(
        label: 'Todo',
        icon: Icons.grid_view_rounded,
        count: stats.total,
        emphasized: true,
        onTap: () => onOpenCatalog(),
      ),
    ];

    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'CATÁLOGO ANIMEDB',
          style: TextStyle(
            color: palette.accent,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Explora por categoría',
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: wide ? 18 : 16.5,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        if (stats.total > 0) ...[
          const SizedBox(height: 4),
          Text(
            '${stats.total} '
            '${stats.total == 1 ? 'título disponible' : 'títulos disponibles'}',
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 11.5,
              height: 1.35,
            ),
          ),
        ],
      ],
    );

    final links = wide
        ? Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            children: [
              for (final item in shortcuts) _ShortcutButton(item: item),
            ],
          )
        : SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              children: [
                for (final item in shortcuts)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _ShortcutButton(item: item),
                  ),
              ],
            ),
          );

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(palette.surface, palette.accent, 0.09)!,
            Color.lerp(palette.surface, palette.background, 0.45)!,
          ],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 28,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(wide ? 20 : 15),
        child: wide
            ? Row(
                children: [
                  copy,
                  const SizedBox(width: 22),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: links,
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [copy, const SizedBox(height: 14), links],
              ),
      ),
    );
  }
}

class _ShortcutItem {
  const _ShortcutItem({
    required this.label,
    required this.icon,
    required this.count,
    required this.onTap,
    this.emphasized = false,
  });

  final String label;
  final IconData icon;
  final int count;
  final VoidCallback onTap;
  final bool emphasized;
}

class _ShortcutButton extends StatelessWidget {
  const _ShortcutButton({required this.item});

  final _ShortcutItem item;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return HomeCardShell(
      onTap: item.onTap,
      borderRadius: BorderRadius.circular(6),
      semanticLabel: '${item.label}, ${item.count} títulos',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: item.emphasized
              ? palette.surfaceElevated.withValues(alpha: 0.95)
              : palette.surfaceElevated.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: item.emphasized
                ? palette.accent.withValues(alpha: 0.45)
                : palette.border,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(item.icon, size: 14, color: palette.textSecondary),
              const SizedBox(width: 6),
              Text(
                item.label,
                style: TextStyle(
                  color: item.emphasized
                      ? palette.textPrimary
                      : palette.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  height: 1.1,
                ),
              ),
              if (item.count > 0) ...[
                const SizedBox(width: 7),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: item.emphasized
                        ? palette.accentSoft
                        : palette.border.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1.5,
                    ),
                    child: Text(
                      '${item.count}',
                      style: TextStyle(
                        color: item.emphasized
                            ? palette.accent
                            : palette.textSecondary,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
