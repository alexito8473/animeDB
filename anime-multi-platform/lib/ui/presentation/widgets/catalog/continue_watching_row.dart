import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/ui/data/models/account/account_models.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'home_carousel_section.dart';

class ContinueWatchingRow extends StatelessWidget {
  const ContinueWatchingRow({super.key, required this.items});

  final List<WatchProgress> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }

    final wide = MediaQuery.sizeOf(context).width >= 900;
    final cardWidth = wide ? 166.0 : 142.0;
    final rowHeight = cardWidth * 1.5 + 76;

    return HomeCarouselSection(
      title: 'Seguir viendo',
      subtitle: 'Retoma justo donde lo dejaste.',
      actionLabel: 'Mi cuenta',
      onAction: () => context.push('/account'),
      itemCount: items.length,
      height: rowHeight,
      itemBuilder: (context, index) => SizedBox(
        width: cardWidth,
        child: _ContinueWatchingCard(item: items[index]),
      ),
    );
  }
}

class _ContinueWatchingCard extends StatelessWidget {
  const _ContinueWatchingCard({required this.item});

  final WatchProgress item;

  int get _percent {
    final computed = item.durationSeconds != null && item.durationSeconds! > 0
        ? (item.positionSeconds / item.durationSeconds!) * 100
        : item.percent.toDouble();
    if (!computed.isFinite) {
      return 2;
    }
    return computed.round().clamp(2, 100);
  }

  String get _episodeTag {
    if (item.seasonNumber != null && item.episodeNumber != null) {
      return 'T${item.seasonNumber} · E${item.episodeNumber}';
    }
    return 'Película';
  }

  String get _detailLine {
    final episode = item.episodeTitle?.trim();
    if (episode != null && episode.isNotEmpty) {
      return '$episode · $_percent% visto';
    }
    return '$_percent% visto';
  }

  String get _location {
    final path = item.resumePath;
    if (item.positionSeconds <= 5) {
      return path;
    }
    final separator = path.contains('?') ? '&' : '?';
    return '$path${separator}t=${item.positionSeconds}';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fraction = (_percent / 100).clamp(0.0, 1.0);

    return HomeCardShell(
      onTap: () => context.push(_location),
      semanticLabel:
          'Continuar ${item.mediaTitle}, $_episodeTag, $_percent% visto',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HomePosterArtwork(
            imageUrl: item.posterUrl,
            fallbackLabel: item.mediaTitle,
            overlays: [
              Positioned(top: 8, left: 8, child: HomeBadge(label: _episodeTag)),
              Positioned(
                top: 8,
                right: 8,
                child: HomeBadge(label: '$_percent%'),
              ),
              Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette.accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x99000000),
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
              ),
              if (item.completed)
                const Positioned(
                  right: 8,
                  bottom: 12,
                  child: Icon(
                    Icons.check_circle,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
            ],
            bottomOverlay: LinearProgressIndicator(
              value: fraction,
              minHeight: 4,
              backgroundColor: Colors.black54,
              color: palette.accent,
            ),
          ),
          const SizedBox(height: 7),
          HomeCardBody(title: item.mediaTitle, subtitle: _detailLine),
        ],
      ),
    );
  }
}
