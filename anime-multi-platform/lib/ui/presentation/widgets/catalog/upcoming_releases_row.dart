import 'package:anime_multi_platform/core/utils/formatters.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/home_feed.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'home_carousel_section.dart';

class UpcomingReleasesRow extends StatelessWidget {
  const UpcomingReleasesRow({super.key, required this.items});

  final List<UpcomingRelease> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }

    final wide = MediaQuery.sizeOf(context).width >= 900;
    final cardWidth = wide ? 158.0 : 134.0;
    final rowHeight = cardWidth * 1.5 + 92;

    return HomeCarouselSection(
      title: 'Próximos estrenos',
      subtitle: 'Fechas señaladas para lo que viene.',
      itemCount: items.length,
      height: rowHeight,
      itemBuilder: (context, index) => SizedBox(
        width: cardWidth,
        child: _UpcomingReleaseCard(release: items[index]),
      ),
    );
  }
}

class _UpcomingReleaseCard extends StatelessWidget {
  const _UpcomingReleaseCard({required this.release});

  final UpcomingRelease release;

  String get _location {
    final slug = Uri.encodeComponent(release.mediaSlug);
    if (release.isEpisode && release.seasonNumber != null) {
      final episode = release.episodeNumber;
      final episodeQuery = episode != null ? '&episode=$episode' : '';
      return '/media/$slug?season=${release.seasonNumber}$episodeQuery';
    }
    return '/media/$slug';
  }

  String get _metaLine {
    if (release.isEpisode &&
        release.seasonNumber != null &&
        release.episodeNumber != null) {
      return '${release.mediaTitle} · T${release.seasonNumber} E${release.episodeNumber}';
    }
    if (release.releaseYear != null) {
      return '${release.mediaTitle} · ${release.releaseYear}';
    }
    return release.mediaTitle;
  }

  @override
  Widget build(BuildContext context) {
    final image = release.isEpisode
        ? release.backdropUrl ?? release.imageUrl
        : release.imageUrl ?? release.backdropUrl;
    final dateLabel = pendingReleaseDateLabel(
      release.airDate,
      release.releaseYear,
    );

    return HomeCardShell(
      onTap: () => context.push(_location),
      semanticLabel: '${release.typeLabel}: ${release.title}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HomePosterArtwork(
            imageUrl: image,
            fallbackLabel: release.title,
            overlays: [
              Positioned(
                top: 8,
                left: 8,
                child: HomeBadge(
                  label: release.typeLabel,
                  accent: release.isEpisode,
                ),
              ),
            ],
            bottomOverlay: Padding(
              padding: const EdgeInsets.all(8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: HomeBadge(
                  label: dateLabel,
                  icon: Icons.calendar_today_outlined,
                ),
              ),
            ),
          ),
          const SizedBox(height: 7),
          HomeCardBody(title: release.title, subtitle: _metaLine),
        ],
      ),
    );
  }
}
