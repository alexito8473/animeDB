import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';

/// Etiqueta compacta para metadatos (año, formato, estado...).
class MetadataChip extends StatelessWidget {
  const MetadataChip({
    super.key,
    required this.label,
    this.highlighted = false,
    this.icon,
  });

  final String label;
  final bool highlighted;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: highlighted
            ? context.palette.accentSoft
            : context.palette.surfaceElevated,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: highlighted ? context.palette.accent : context.palette.border,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: context.palette.textSecondary),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
