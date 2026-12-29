import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/widgets/app_focus_ring.dart';
import 'package:anime_multi_platform/shared/widgets/poster_image.dart';
import 'package:anime_multi_platform/shared/widgets/section_header.dart';
import 'package:material_ui/material_ui.dart';

/// Fila horizontal del inicio con cabecera reutilizable.
///
/// Gestiona el padding lateral responsive y deja que cada tarjeta defina su
/// propio ancho y contenido.
class HomeCarouselSection extends StatelessWidget {
  const HomeCarouselSection({
    super.key,
    required this.title,
    required this.itemCount,
    required this.height,
    required this.itemBuilder,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.spacing = 12,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final int itemCount;
  final double height;
  final double spacing;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) {
    if (itemCount == 0) {
      return const SizedBox.shrink();
    }

    final wide = MediaQuery.sizeOf(context).width >= 900;
    final horizontal = wide ? 40.0 : 18.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: horizontal),
          child: SectionHeader(
            title: title,
            subtitle: subtitle,
            actionLabel: actionLabel,
            onAction: onAction,
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: height,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            padding: EdgeInsets.fromLTRB(horizontal, 4, horizontal, 8),
            itemCount: itemCount,
            separatorBuilder: (context, index) => SizedBox(width: spacing),
            itemBuilder: itemBuilder,
          ),
        ),
      ],
    );
  }
}

/// Contenedor pulsable con foco visible para tarjetas del inicio.
class HomeCardShell extends StatelessWidget {
  const HomeCardShell({
    super.key,
    required this.child,
    required this.onTap,
    this.borderRadius = const BorderRadius.all(Radius.circular(10)),
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback onTap;
  final BorderRadius borderRadius;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      button: true,
      label: semanticLabel,
      child: AppFocusRing(
        borderRadius: borderRadius,
        inset: 2,
        child: Material(
          color: Colors.transparent,
          borderRadius: borderRadius,
          child: InkWell(
            onTap: onTap,
            borderRadius: borderRadius,
            focusColor: Colors.transparent,
            hoverColor: palette.textPrimary.withValues(alpha: 0.05),
            splashColor: palette.accentSoft,
            highlightColor: palette.accentSoft,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Contenedor de imagen 2:3 con degradado y etiquetas superpuestas.
class HomePosterArtwork extends StatelessWidget {
  const HomePosterArtwork({
    super.key,
    required this.imageUrl,
    required this.fallbackLabel,
    this.width,
    this.overlays = const [],
    this.bottomOverlay,
  });

  final Uri? imageUrl;
  final String fallbackLabel;
  final double? width;
  final List<Widget> overlays;
  final Widget? bottomOverlay;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 2 / 3,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x66000000),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(7),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (imageUrl != null)
                PosterImage(url: imageUrl, borderRadius: BorderRadius.zero)
              else
                _PosterFallback(label: fallbackLabel),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.28),
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.78),
                    ],
                    stops: const [0, 0.38, 1],
                  ),
                ),
              ),
              ...overlays,
              if (bottomOverlay != null)
                Positioned(left: 0, right: 0, bottom: 0, child: bottomOverlay!),
            ],
          ),
        ),
      ),
    );
  }
}

class _PosterFallback extends StatelessWidget {
  const _PosterFallback({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.surfaceElevated, palette.surface],
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Text(
            label,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              height: 1.3,
            ),
          ),
        ),
      ),
    );
  }
}

class HomeBadge extends StatelessWidget {
  const HomeBadge({
    super.key,
    required this.label,
    this.icon,
    this.accent = false,
  });

  final String label;
  final IconData? icon;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: accent ? palette.accent : Colors.black.withValues(alpha: 0.68),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: accent
              ? Colors.transparent
              : Colors.white.withValues(alpha: 0.16),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, color: Colors.white, size: 11),
              const SizedBox(width: 3),
            ],
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.2,
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Texto de cuerpo de una tarjeta: título, subtítulo y línea auxiliar.
class HomeCardBody extends StatelessWidget {
  const HomeCardBody({
    super.key,
    required this.title,
    this.subtitle,
    this.meta,
  });

  final String title;
  final String? subtitle;
  final String? meta;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            height: 1.18,
          ),
        ),
        if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            subtitle!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 11,
              height: 1.2,
            ),
          ),
        ],
        if (meta != null && meta!.trim().isNotEmpty) ...[
          const SizedBox(height: 1),
          Text(
            meta!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.textSecondary.withValues(alpha: 0.8),
              fontSize: 10.5,
              height: 1.2,
            ),
          ),
        ],
      ],
    );
  }
}
