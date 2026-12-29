import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/core/utils/formatters.dart';
import 'package:anime_multi_platform/shared/widgets/poster_image.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/home_feed.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'home_carousel_section.dart';

class LatestEpisodesRow extends StatelessWidget {
  const LatestEpisodesRow({super.key, required this.items});

  final List<LatestEpisode> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }

    final wide = MediaQuery.sizeOf(context).width >= 900;
    final cardWidth = wide ? 274.0 : 236.0;
    final rowHeight = cardWidth * 9 / 16 + 76;

    return HomeCarouselSection(
      title: 'Últimos episodios',
      subtitle: 'Lo más reciente del catálogo, listo para ver.',
      itemCount: items.length,
      height: rowHeight,
      itemBuilder: (context, index) => SizedBox(
        width: cardWidth,
        child: _LatestEpisodeCard(episode: items[index]),
      ),
    );
  }
}

class _LatestEpisodeCard extends StatelessWidget {
  const _LatestEpisodeCard({required this.episode});

  final LatestEpisode episode;

  @override
  Widget build(BuildContext context) {
    final duration = formatSeconds(episode.durationSeconds);
    final location =
        '/media/${Uri.encodeComponent(episode.mediaSlug)}'
        '?season=${episode.seasonNumber}&episode=${episode.episodeNumber}';

    return HomeCardShell(
      onTap: () => context.push(location),
      semanticLabel:
          'Ver ${episode.title} de ${episode.mediaTitle}, ${episode.code}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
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
                    if (episode.imageUrl != null)
                      PosterImage(
                        url: episode.imageUrl,
                        borderRadius: BorderRadius.zero,
                      )
                    else
                      _EpisodeFallback(label: episode.mediaTitle),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.22),
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.7),
                          ],
                          stops: const [0, 0.45, 1],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 8,
                      left: 8,
                      child: HomeBadge(label: episode.code),
                    ),
                    if (duration.isNotEmpty)
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: HomeBadge(label: duration),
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
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          HomeCardBody(title: episode.title, subtitle: episode.mediaTitle),
        ],
      ),
    );
  }
}

class _EpisodeFallback extends StatelessWidget {
  const _EpisodeFallback({required this.label});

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
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
