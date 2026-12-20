import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/domain/media_enums.dart';
import 'package:anime_multi_platform/shared/widgets/poster_image.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/media_summary.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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
    final accent = context.palette.accent;

    final scale = (cardWidth / 180).clamp(0.72, 1.0);

    final titleSize = 12.5 * scale;
    final metaSize = 8.5 * scale;
    final spacing = 4.0 * scale;
    final radius = 8.0 * scale;

    final metaParts = <String>[
      if (widget.media.releaseYear != null) '${widget.media.releaseYear}',
      widget.media.format.label,
    ];

    return AnimatedScale(
      scale: highlighted ? 1.02 : 1.0,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: Container(
        padding: widget.padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 2 / 3,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(radius),
                  border: Border.all(
                    color: highlighted ? accent : Colors.transparent,
                    width: 2.0 * scale,
                  ),
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(radius),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _openDetail(context),
                    onFocusChange: _handleFocusChange,
                    focusColor: accent.withValues(alpha: 0.16),
                    highlightColor: accent.withValues(alpha: 0.24),
                    hoverColor: context.palette.accentSoft,
                    borderRadius: BorderRadius.circular(radius),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        PosterImage(
                          url: widget.media.posterUrl,
                          borderRadius: BorderRadius.zero,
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
                      ],
                    ),
                  ),
                ),
              ),
            ),

            SizedBox(height: spacing),

            Text(
              widget.media.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: highlighted ? accent : context.palette.textPrimary,
                fontSize: titleSize,
                fontWeight: FontWeight.w600,
                height: 1.05,
              ),
            ),

            SizedBox(height: 2 * scale),

            Text(
              metaParts.join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.palette.textSecondary,
                fontSize: metaSize,
                height: 1.0,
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
        color: Colors.black.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(5 * scale),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 6 * scale,
          vertical: 3 * scale,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: Colors.white,
            fontSize: 9 * scale,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
