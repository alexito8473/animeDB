import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import 'app_focus_ring.dart';

/// Fila de casilla con una sola parada de foco para mando y teclado.
///
/// La casilla interior no recibe foco ni punteros: toda la fila se activa con
/// el mando, el teclado o el toque, evitando saltos dobles de foco.
class AppCheckboxTile extends StatelessWidget {
  const AppCheckboxTile({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    this.expand = false,
    this.enabled = true,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;
  final bool expand;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: [
          ExcludeFocus(
            child: IgnorePointer(
              child: SizedBox(
                width: 24,
                height: 24,
                child: Checkbox(
                  value: value,
                  onChanged: enabled ? (_) => onChanged(!value) : null,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (expand)
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: enabled ? palette.textPrimary : palette.textSecondary,
                  fontSize: 13,
                ),
              ),
            )
          else
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: enabled ? palette.textPrimary : palette.textSecondary,
                  fontSize: 13,
                ),
              ),
            ),
        ],
      ),
    );

    return Semantics(
      checked: value,
      enabled: enabled,
      label: label,
      child: AppFocusRing(
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          focusColor: palette.focusSoft,
          canRequestFocus: enabled,
          onTap: enabled ? () => onChanged(!value) : null,
          child: content,
        ),
      ),
    );
  }
}
