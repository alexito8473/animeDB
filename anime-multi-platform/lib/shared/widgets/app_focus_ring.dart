import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';

/// Anillo de foco homogéneo para elementos navegables con mando o teclado.
///
/// Escucha el foco de cualquiera de sus descendientes sin convertirse en un
/// paso adicional de navegación. El borde se dibuja en una capa superpuesta
/// para no alterar el tamaño del contenido.
class AppFocusRing extends StatefulWidget {
  const AppFocusRing({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
    this.fill = true,
    this.borderWidth = 3,
    this.inset = 0,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final bool fill;
  final double borderWidth;
  final double inset;

  @override
  State<AppFocusRing> createState() => _AppFocusRingState();
}

class _AppFocusRingState extends State<AppFocusRing> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) {
        if (focused != _focused && mounted) {
          setState(() => _focused = focused);
        }
      },
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          Positioned.fill(
            child: IgnorePointer(
              child: Padding(
                padding: EdgeInsets.all(widget.inset),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  curve: Curves.easeOut,
                  decoration: BoxDecoration(
                    color: _focused && widget.fill
                        ? palette.focusSoft
                        : Colors.transparent,
                    borderRadius: widget.borderRadius,
                    border: Border.all(
                      color: _focused
                          ? palette.focusBorder
                          : Colors.transparent,
                      width: widget.borderWidth,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
