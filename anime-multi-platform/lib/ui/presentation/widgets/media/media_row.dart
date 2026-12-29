import 'package:anime_multi_platform/ui/domain/entities/media/media_summary.dart';
import 'package:material_ui/material_ui.dart';

import '../catalog/home_carousel_section.dart';
import 'media_card.dart';

class MediaRow extends StatelessWidget {
  const MediaRow({
    super.key,
    required this.title,
    required this.items,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final List<MediaSummary> items;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }

    final screenWidth = MediaQuery.sizeOf(context).width;
    final cardWidth = screenWidth >= 900 ? 178.0 : 138.0;
    // Portada 2:3, título (2 líneas) y metadatos. El margen extra evita
    // desbordes de 1-2 px con las métricas de fuente por defecto.
    final rowHeight = cardWidth * 1.5 + 80;

    return HomeCarouselSection(
      title: title,
      subtitle: subtitle,
      actionLabel: actionLabel,
      onAction: onAction,
      itemCount: items.length,
      height: rowHeight,
      spacing: 10,
      itemBuilder: (context, index) {
        return MediaCard(media: items[index], width: cardWidth);
      },
    );
  }
}
