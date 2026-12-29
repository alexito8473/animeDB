import 'package:anime_multi_platform/ui/domain/entities/media/home_feed.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'home_carousel_section.dart';

class LatestSeasonsRow extends StatelessWidget {
  const LatestSeasonsRow({super.key, required this.items});

  final List<LatestSeason> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }

    final wide = MediaQuery.sizeOf(context).width >= 900;
    final cardWidth = wide ? 158.0 : 134.0;
    final rowHeight = cardWidth * 1.5 + 92;

    return HomeCarouselSection(
      title: 'Últimas temporadas',
      subtitle: 'Temporadas recién añadidas al catálogo.',
      itemCount: items.length,
      height: rowHeight,
      itemBuilder: (context, index) => SizedBox(
        width: cardWidth,
        child: _LatestSeasonCard(season: items[index]),
      ),
    );
  }
}

class _LatestSeasonCard extends StatelessWidget {
  const _LatestSeasonCard({required this.season});

  final LatestSeason season;

  @override
  Widget build(BuildContext context) {
    final location =
        '/media/${Uri.encodeComponent(season.mediaSlug)}'
        '?season=${season.seasonNumber}';
    final metaParts = <String>[
      if (season.releaseYear != null) '${season.releaseYear}',
      season.episodeCountLabel,
    ];

    return HomeCardShell(
      onTap: () => context.push(location),
      semanticLabel:
          '${season.displayTitle} de ${season.mediaTitle}, '
          '${season.episodeCountLabel}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HomePosterArtwork(
            imageUrl: season.posterUrl ?? season.backdropUrl,
            fallbackLabel: season.mediaTitle,
            overlays: [
              Positioned(
                top: 8,
                left: 8,
                child: HomeBadge(
                  label: 'T${season.seasonNumber}',
                  accent: true,
                ),
              ),
              Positioned(
                right: 8,
                bottom: 8,
                child: HomeBadge(label: season.episodeCountLabel),
              ),
              Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.62),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.75),
                      width: 1.5,
                    ),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          HomeCardBody(
            title: season.displayTitle,
            subtitle: season.mediaTitle,
            meta: metaParts.join(' · '),
          ),
        ],
      ),
    );
  }
}
