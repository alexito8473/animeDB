import 'package:anime_multi_platform/shared/widgets/section_header.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/media_summary.dart';
import 'package:material_ui/material_ui.dart';

import 'media_card.dart';

class MediaRow extends StatelessWidget {
  const MediaRow({
    super.key,
    required this.title,
    required this.items,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final List<MediaSummary> items;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }

    final screenWidth = MediaQuery.sizeOf(context).width;
    final cardWidth = screenWidth >= 900 ? 174.0 : 142.0;
    // Portada 2:3, título (2 líneas) y metadatos. El margen extra evita
    // desbordes de 1-2 px con las métricas de fuente por defecto.
    final rowHeight = cardWidth * 1.5 + 76;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: title,
          actionLabel: actionLabel,
          onAction: onAction,
        ),
        SizedBox(
          height: rowHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(bottom: 4),
            itemCount: items.length,
            separatorBuilder: (context, index) => const SizedBox(width: 14),
            itemBuilder: (context, index) {
              return MediaCard(media: items[index], width: cardWidth);
            },
          ),
        ),
      ],
    );
  }
}
