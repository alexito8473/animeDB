import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/core/utils/formatters.dart';
import 'package:anime_multi_platform/shared/domain/media_enums.dart';
import 'package:anime_multi_platform/shared/widgets/poster_image.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/season.dart';
import 'package:material_ui/material_ui.dart';

class EpisodeTile extends StatelessWidget {
  const EpisodeTile({
    super.key,
    required this.episode,
    required this.onPlay,
    this.watched = false,
    this.highlighted = false,
    this.footer,
  });

  final Episode episode;
  final VoidCallback? onPlay;
  final bool watched;

  /// Resalta el episodio preseleccionado desde un enlace directo.
  final bool highlighted;
  final Widget? footer;

  bool get _enabled => onPlay != null && episode.isPlayable;

  @override
  Widget build(BuildContext context) {
    final duration = formatSeconds(episode.durationSeconds);
    final isUpcoming = episode.status == EpisodeStatus.upcoming;

    final meta = <String>[
      'E${episode.episodeNumber.toString().padLeft(2, '0')}',
      if (duration.isNotEmpty) duration,
      if (watched) 'Visto',
      if (isUpcoming) 'Próximamente' else if (!episode.isPlayable) 'Sin vídeo',
    ];

    return Material(
      color: highlighted
          ? Color.alphaBlend(
              context.palette.accent.withValues(alpha: 0.14),
              context.palette.surface,
            )
          : context.palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: highlighted
            ? BorderSide(color: context.palette.accent, width: 1.5)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _enabled ? onPlay : null,
        focusColor: context.palette.accentSoft,
        hoverColor: Colors.white10,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 128,
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(9),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            PosterImage(
                              url: episode.thumbnailUrl,
                              borderRadius: BorderRadius.zero,
                            ),
                            if (_enabled)
                              const Center(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: Color(0xB3000000),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Padding(
                                    padding: EdgeInsets.all(7),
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
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          meta.join(' · '),
                          style: TextStyle(
                            color: context.palette.textSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          episode.displayTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _enabled
                                ? context.palette.textPrimary
                                : context.palette.textSecondary,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (episode.synopsis != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            episode.synopsis!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.palette.textSecondary,
                              fontSize: 12.5,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (_enabled)
                    Padding(
                      padding: EdgeInsets.only(left: 4, top: 2),
                      child: Icon(
                        Icons.play_circle_outline,
                        color: context.palette.textSecondary,
                        size: 22,
                      ),
                    ),
                ],
              ),
              if (footer != null) ...[const SizedBox(height: 6), footer!],
            ],
          ),
        ),
      ),
    );
  }
}
