import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/core/utils/formatters.dart';
import 'package:anime_multi_platform/shared/widgets/metadata_chip.dart';
import 'package:anime_multi_platform/shared/widgets/poster_image.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/media_detail.dart';
import 'package:material_ui/material_ui.dart';

class MediaDetailHeader extends StatelessWidget {
  const MediaDetailHeader({
    super.key,
    required this.detail,
    required this.primaryAction,
    required this.posterWidth,
  });

  final MediaDetail detail;
  final Widget primaryAction;
  final double posterWidth;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final wide = MediaQuery.sizeOf(context).width >= 720;
    final chips = <Widget>[
      MetadataChip(label: detail.format.label, highlighted: true),
      if (detail.releaseYear != null)
        MetadataChip(
          label: formatYearRange(detail.releaseYear, detail.endYear),
        ),
      if (detail.status.label.isNotEmpty)
        MetadataChip(label: detail.status.label),
      if (detail.minAge != null) MetadataChip(label: ageRating(detail.minAge)),
      if (detail.durationMinutes != null)
        MetadataChip(label: formatMinutes(detail.durationMinutes)),
      if (detail.seasonCount > 0)
        MetadataChip(
          label: detail.seasonCount == 1
              ? '1 temporada'
              : '${detail.seasonCount} temporadas',
        ),
      if (detail.episodeCount > 0)
        MetadataChip(
          label: detail.episodeCount == 1
              ? '1 episodio'
              : '${detail.episodeCount} episodios',
        ),
    ];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: posterWidth,
          child: AspectRatio(
            aspectRatio: 2 / 3,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.white24, width: 1),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x99000000),
                    blurRadius: 28,
                    offset: Offset(0, 12),
                  ),
                ],
              ),
              child: PosterImage(
                url: detail.posterUrl,
                borderRadius: BorderRadius.circular(5),
              ),
            ),
          ),
        ),
        SizedBox(width: wide ? 26 : 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                detail.title,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: wide ? 36 : 25,
                  fontWeight: FontWeight.w900,
                  height: 1.05,
                  letterSpacing: -0.9,
                ),
              ),
              if (detail.originalTitle != null &&
                  detail.originalTitle != detail.title) ...[
                const SizedBox(height: 5),
                Text(
                  detail.originalTitle!,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 13.5,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(spacing: 7, runSpacing: 7, children: chips),
              if (detail.genres.isNotEmpty) ...[
                const SizedBox(height: 11),
                Text(
                  detail.genres.map((genre) => genre.name).join('  ·  '),
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  primaryAction,
                  if (detail.studio != null)
                    _TextBadge(
                      icon: Icons.apartment_outlined,
                      label: detail.studio!,
                    ),
                  if (detail.country != null)
                    _TextBadge(icon: Icons.public, label: detail.country!),
                ],
              ),
              if (detail.synopsis != null) ...[
                const SizedBox(height: 20),
                Text(
                  detail.synopsis!,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 14.5,
                    height: 1.55,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _TextBadge extends StatelessWidget {
  const _TextBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: context.palette.textSecondary),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            color: context.palette.textSecondary,
            fontSize: 12.5,
          ),
        ),
      ],
    );
  }
}
