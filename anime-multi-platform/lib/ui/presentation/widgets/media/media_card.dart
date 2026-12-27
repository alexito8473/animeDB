import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/domain/media_enums.dart';
import 'package:anime_multi_platform/shared/widgets/poster_image.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/media_summary.dart';
import 'package:flutter/gestures.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Tarjeta de título con estética de catálogo de streaming.
///
/// Al pasar el ratón o recibir foco (mando/teclado) se eleva ligeramente y
/// muestra una capa con el botón de reproducir.
class MediaCard extends StatefulWidget {
  const MediaCard({
    super.key,
    required this.media,
    this.width,
    this.padding = const EdgeInsets.all(3),
  });

  final MediaSummary media;
  final double? width;
  final EdgeInsetsGeometry padding;

  @override
  State<MediaCard> createState() => _MediaCardState();
}

class _MediaCardState extends State<MediaCard> {
  late final ValueNotifier<bool> _highlighted;

  @override
  void initState() {
    super.initState();
    _highlighted = ValueNotifier<bool>(false);
  }

  @override
  void dispose() {
    _highlighted.dispose();
    super.dispose();
  }

  void _updateHighlight(bool value) {
    if (_highlighted.value != value) {
      _highlighted.value = value;
    }
  }

  void _onEnterMouse(PointerEnterEvent event) {
    _updateHighlight(true);
  }

  void _onExitMouse(PointerExitEvent event) {
    _updateHighlight(false);
  }

  void _handleFocusChange(bool hasFocus) {
    _updateHighlight(hasFocus);

    if (hasFocus && mounted) {
      Scrollable.ensureVisible(
        context,
        alignment: 0.2,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
      );
    }
  }

  void _openDetail(BuildContext context) {
    context.push('/media/${Uri.encodeComponent(widget.media.slug)}');
  }

  Widget _createContent(
    BuildContext context,
    double cardWidth,
    bool highlighted,
  ) {
    final palette = context.palette;
    final scale = (cardWidth / 180).clamp(0.76, 1.0);
    final titleSize = 12.5 * scale;
    final metaSize = 9.0 * scale;
    final radius = 4.0 * scale;
    final metaParts = <String>[
      if (widget.media.releaseYear != null) '${widget.media.releaseYear}',
      widget.media.format.label,
    ];

    return Transform.scale(
      scale: highlighted ? 1.05 : 1.0,
      alignment: Alignment.center,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        padding: widget.padding,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius + 2),
          boxShadow: highlighted
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.55),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ]
              : const [],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 2 / 3,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(radius + 2),
                  border: Border.all(
                    color: highlighted
                        ? palette.focusBorder
                        : Colors.transparent,
                    width: 2.0 * scale,
                  ),
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(radius + 2),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _openDetail(context),
                    onFocusChange: _handleFocusChange,
                    focusColor: Colors.transparent,
                    highlightColor: Colors.transparent,
                    hoverColor: Colors.transparent,
                    borderRadius: BorderRadius.circular(radius + 2),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        PosterImage(
                          url: widget.media.posterUrl,
                          borderRadius: BorderRadius.zero,
                        ),
                        // Oscurecimiento inferior para superponer metadatos.
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Colors.transparent,
                                Color(0x99000000),
                              ],
                              stops: [0, 0.55, 1],
                            ),
                          ),
                        ),
                        AnimatedOpacity(
                          duration: const Duration(milliseconds: 140),
                          opacity: highlighted ? 1 : 0,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.28),
                            ),
                            child: Center(
                              child: Container(
                                width: 40 * scale,
                                height: 40 * scale,
                                decoration: BoxDecoration(
                                  color: palette.accent,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 1.5,
                                  ),
                                ),
                                child: Icon(
                                  Icons.play_arrow_rounded,
                                  color: Colors.white,
                                  size: 28 * scale,
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (widget.media.format == MediaFormat.movie)
                          Positioned(
                            top: 5 * scale,
                            left: 5 * scale,
                            child: _FormatBadge(
                              label: widget.media.format.label,
                              scale: scale,
                            ),
                          ),
                        if (widget.media.releaseYear != null)
                          Positioned(
                            right: 6 * scale,
                            bottom: 5 * scale,
                            child: Text(
                              '${widget.media.releaseYear}',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 9.5 * scale,
                                fontWeight: FontWeight.w800,
                                shadows: const [
                                  Shadow(color: Colors.black, blurRadius: 6),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(height: 5 * scale),
            Text(
              widget.media.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: highlighted
                    ? palette.textPrimary
                    : palette.textPrimary.withValues(alpha: 0.92),
                fontSize: titleSize,
                fontWeight: FontWeight.w700,
                height: 1.1,
              ),
            ),
            SizedBox(height: 2 * scale),
            Text(
              metaParts.join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: metaSize,
                height: 1.0,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: _onEnterMouse,
      onExit: _onExitMouse,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final availableWidth =
              widget.width ??
              (constraints.hasBoundedWidth ? constraints.maxWidth : 180.0);

          return SizedBox(
            width: widget.width,
            child: ValueListenableBuilder<bool>(
              valueListenable: _highlighted,
              builder: (context, highlighted, child) {
                return _createContent(context, availableWidth, highlighted);
              },
            ),
          );
        },
      ),
    );
  }
}

class _FormatBadge extends StatelessWidget {
  const _FormatBadge({required this.label, this.scale = 1.0});

  final String label;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.palette.accent,
        borderRadius: BorderRadius.circular(2 * scale),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 5 * scale,
          vertical: 2 * scale,
        ),
        child: Text(
          label.toUpperCase(),
          style: TextStyle(
            color: Colors.white,
            fontSize: 7.5 * scale,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.4 * scale,
          ),
        ),
      ),
    );
  }
}
