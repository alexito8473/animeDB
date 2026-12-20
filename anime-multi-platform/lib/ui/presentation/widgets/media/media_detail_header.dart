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
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 24,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: PosterImage(
                url: detail.posterUrl,
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                detail.title,
                style: TextStyle(
                  color: context.palette.textPrimary,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  height: 1.08,
                  letterSpacing: -0.5,
                ),
              ),
              if (detail.originalTitle != null &&
                  detail.originalTitle != detail.title) ...[
                const SizedBox(height: 4),
                Text(
                  detail.originalTitle!,
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 14,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(spacing: 7, runSpacing: 7, children: chips),
              if (detail.genres.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  detail.genres.map((genre) => genre.name).join(' · '),
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ],
              const SizedBox(height: 16),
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
                const SizedBox(height: 18),
                Text(
                  detail.synopsis!,
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 14,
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
