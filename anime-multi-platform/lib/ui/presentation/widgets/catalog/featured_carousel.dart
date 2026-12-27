import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/widgets/poster_image.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/media_summary.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Cabecera tipo cartelera (billboard) con los títulos destacados.
class FeaturedCarousel extends StatefulWidget {
  const FeaturedCarousel({super.key, required this.items});

  final List<MediaSummary> items;

  @override
  State<FeaturedCarousel> createState() => _FeaturedCarouselState();
}

class _FeaturedCarouselState extends State<FeaturedCarousel> {
  late final PageController _controller;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _controller = PageController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    if (index < 0 || index >= widget.items.length) {
      return;
    }
    _controller.animateToPage(
      index,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) {
      return const SizedBox.shrink();
    }

    final width = MediaQuery.sizeOf(context).width;
    final height = width < 600 ? 360.0 : (width < 1100 ? 430.0 : 520.0);

    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: widget.items.length,
            onPageChanged: (index) => setState(() => _index = index),
            itemBuilder: (context, index) {
              return _FeaturedSlide(
                media: widget.items[index],
                wide: width >= 900,
                autofocus: index == 0,
              );
            },
          ),
          if (width >= 720 && widget.items.length > 1) ...[
            Positioned(
              left: 10,
              top: 0,
              bottom: 0,
              child: Center(
                child: _CarouselArrow(
                  icon: Icons.chevron_left,
                  tooltip: 'Anterior',
                  onPressed: _index == 0 ? null : () => _goTo(_index - 1),
                ),
              ),
            ),
            Positioned(
              right: 10,
              top: 0,
              bottom: 0,
              child: Center(
                child: _CarouselArrow(
                  icon: Icons.chevron_right,
                  tooltip: 'Siguiente',
                  onPressed: _index >= widget.items.length - 1
                      ? null
                      : () => _goTo(_index + 1),
                ),
              ),
            ),
          ],
          Positioned(
            left: width >= 900 ? 40 : 22,
            bottom: 18,
            child: _Dots(count: widget.items.length, selectedIndex: _index),
          ),
        ],
      ),
    );
  }
}

class _FeaturedSlide extends StatelessWidget {
  const _FeaturedSlide({
    required this.media,
    required this.wide,
    required this.autofocus,
  });

  final MediaSummary media;
  final bool wide;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final image = media.backdropUrl ?? media.posterUrl;

    final meta = <String>[
      if (media.releaseYear != null) '${media.releaseYear}',
      if (media.category.label.isNotEmpty) media.category.label,
      media.format.label,
    ];

    return Stack(
      fit: StackFit.expand,
      children: [
        PosterImage(url: image, borderRadius: BorderRadius.zero),
        // Degradado lateral para leer el texto sobre cualquier imagen.
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                palette.background.withValues(alpha: 0.96),
                palette.background.withValues(alpha: 0.55),
                Colors.transparent,
              ],
              stops: const [0, 0.48, 0.9],
            ),
          ),
        ),
        // Degradado inferior que funde la cartelera con el fondo de la página.
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                palette.background.withValues(alpha: 0.55),
                Colors.transparent,
                palette.background.withValues(alpha: 0.5),
                palette.background,
              ],
              stops: const [0, 0.22, 0.72, 1],
            ),
          ),
        ),
        Positioned(
          left: wide ? 40 : 22,
          right: wide ? 40 : 22,
          bottom: wide ? 54 : 46,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: palette.accent,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: const Text(
                        'DESTACADO',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        meta.join('  ·  '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  media.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: wide ? 48 : 32,
                    fontWeight: FontWeight.w900,
                    height: 1.02,
                    letterSpacing: -1.2,
                    shadows: const [
                      BoxShadow(
                        color: Colors.black54,
                        blurRadius: 18,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      autofocus: autofocus,
                      onPressed: () => context.push(
                        '/media/${Uri.encodeComponent(media.slug)}',
                      ),
                      icon: const Icon(Icons.play_arrow_rounded, size: 24),
                      label: const Text('Ver detalles'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => context.push(
                        '/media/${Uri.encodeComponent(media.slug)}',
                      ),
                      icon: const Icon(Icons.info_outline, size: 20),
                      label: const Text('Más información'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        backgroundColor: Colors.white.withValues(alpha: 0.16),
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.35),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CarouselArrow extends StatelessWidget {
  const _CarouselArrow({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton.filledTonal(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon),
      style: IconButton.styleFrom(
        backgroundColor: Colors.black.withValues(alpha: 0.5),
        foregroundColor: Colors.white,
        disabledBackgroundColor: Colors.black.withValues(alpha: 0.18),
        disabledForegroundColor: Colors.white24,
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.selectedIndex});

  final int count;
  final int selectedIndex;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var index = 0; index < count; index++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            margin: const EdgeInsets.only(right: 6),
            width: index == selectedIndex ? 22 : 8,
            height: 4,
            decoration: BoxDecoration(
              color: index == selectedIndex
                  ? context.palette.accent
                  : Colors.white38,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
      ],
    );
  }
}
