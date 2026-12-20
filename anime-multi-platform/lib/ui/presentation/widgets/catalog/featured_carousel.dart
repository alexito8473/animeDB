import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/widgets/poster_image.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/media_summary.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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
    final height = width < 600 ? 320.0 : 410.0;

    return SizedBox(
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            PageView.builder(
              controller: _controller,
              itemCount: widget.items.length,
              onPageChanged: (index) => setState(() => _index = index),
              itemBuilder: (context, index) {
                return _FeaturedSlide(
                  media: widget.items[index],
                  autofocus: index == 0,
                );
              },
            ),
            if (width >= 720 && widget.items.length > 1) ...[
              Positioned(
                left: 14,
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
                right: 14,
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
              right: 22,
              bottom: 18,
              child: _Dots(count: widget.items.length, selectedIndex: _index),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeaturedSlide extends StatelessWidget {
  const _FeaturedSlide({required this.media, required this.autofocus});

  final MediaSummary media;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final image = media.backdropUrl ?? media.posterUrl;

    return Stack(
      fit: StackFit.expand,
      children: [
        PosterImage(url: image, borderRadius: BorderRadius.zero),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                Color(0xE609090D),
                Color(0x5509090D),
                Colors.transparent,
              ],
            ),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Color(0xDD09090D)],
              stops: [0.3, 1],
            ),
          ),
        ),
        Positioned(
          left: 24,
          right: 24,
          bottom: 24,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _Pill(label: media.format.label, highlighted: true),
                    if (media.category.label.isNotEmpty)
                      _Pill(label: media.category.label),
                    if (media.releaseYear != null)
                      _Pill(label: '${media.releaseYear}'),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  media.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    height: 1.05,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  autofocus: autofocus,
                  onPressed: () =>
                      context.push('/media/${Uri.encodeComponent(media.slug)}'),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Ver detalles'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, this.highlighted = false});

  final String label;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: highlighted ? context.palette.accent : Colors.black54,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: highlighted ? context.palette.accent : Colors.white24,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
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
        backgroundColor: Colors.black.withValues(alpha: 0.45),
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
            margin: const EdgeInsets.only(left: 5),
            width: index == selectedIndex ? 20 : 7,
            height: 7,
            decoration: BoxDecoration(
              color: index == selectedIndex
                  ? context.palette.accent
                  : Colors.white38,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
      ],
    );
  }
}
