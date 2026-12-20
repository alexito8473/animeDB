import 'package:material_ui/material_ui.dart';

/// Desplaza el scroll para mantener visible el hijo cuando recibe el foco.
///
/// El desplazamiento se hace en el siguiente frame para que el foco y el
/// tamaño del campo ya estén actualizados. Se usa en Ajustes para que el
/// campo de URL no quede oculto detrás del resto de tarjetas.
class AutoScrollOnFocus extends StatefulWidget {
  const AutoScrollOnFocus({
    super.key,
    required this.focusNode,
    required this.child,
    this.alignment = 0.35,
  });

  final FocusNode focusNode;
  final Widget child;
  final double alignment;

  @override
  State<AutoScrollOnFocus> createState() => _AutoScrollOnFocusState();
}

class _AutoScrollOnFocusState extends State<AutoScrollOnFocus> {
  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(covariant AutoScrollOnFocus oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_onFocusChanged);
      widget.focusNode.addListener(_onFocusChanged);
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocusChanged);
    super.dispose();
  }

  void _onFocusChanged() {
    if (!mounted || !widget.focusNode.hasFocus) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.focusNode.hasFocus) {
        return;
      }
      Scrollable.ensureVisible(
        context,
        alignment: widget.alignment,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
