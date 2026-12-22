import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/input/input_mode_controller.dart';
import '../../app/theme/app_theme.dart';
import 'on_screen_keyboard.dart';

/// Campo de texto que cambia según el modo de entrada.
///
/// En [InputMode.typing] es un `TextField` normal. En [InputMode.remote] es un
/// botón enfocable que abre el teclado en pantalla, sin lanzar el IME del
/// sistema ni atrapar el foco del mando.
class RemoteAwareTextField extends StatelessWidget {
  const RemoteAwareTextField({
    super.key,
    required this.controller,
    required this.decoration,
    this.focusNode,
    this.style,
    this.keyboardType,
    this.textInputAction,
    this.autocorrect = false,
    this.enabled = true,
    this.onChanged,
    this.onSubmitted,
    this.keyboardTitle,
    this.urlMode = false,
    this.obscureText = false,
    this.autofocus = false,
    this.maxLines = 1,
  });

  final TextEditingController controller;
  final InputDecoration decoration;
  final FocusNode? focusNode;
  final TextStyle? style;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool autocorrect;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? keyboardTitle;
  final bool urlMode;
  final bool obscureText;
  final bool autofocus;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final inputMode = context.watch<InputModeController?>();
    final remote =
        inputMode?.isRemote ??
        InputModeController.defaultMode == InputMode.remote;
    if (!remote) {
      return TextField(
        controller: controller,
        focusNode: focusNode,
        autofocus: autofocus,
        enabled: enabled,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        autocorrect: autocorrect,
        obscureText: obscureText,
        maxLines: obscureText ? 1 : maxLines,
        style: style,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        decoration: decoration,
      );
    }

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        return _RemoteFieldButton(
          text: value.text,
          decoration: decoration,
          focusNode: focusNode,
          enabled: enabled,
          urlMode: urlMode,
          keyboardTitle: keyboardTitle,
          obscureText: obscureText,
          autofocus: autofocus,
          onAccepted: (accepted) {
            controller.value = TextEditingValue(
              text: accepted,
              selection: TextSelection.collapsed(offset: accepted.length),
            );
            onChanged?.call(accepted);
            onSubmitted?.call(accepted);
          },
        );
      },
    );
  }
}

class _RemoteFieldButton extends StatelessWidget {
  const _RemoteFieldButton({
    required this.text,
    required this.decoration,
    required this.focusNode,
    required this.enabled,
    required this.urlMode,
    required this.keyboardTitle,
    required this.obscureText,
    required this.autofocus,
    required this.onAccepted,
  });

  final String text;
  final InputDecoration decoration;
  final FocusNode? focusNode;
  final bool enabled;
  final bool urlMode;
  final String? keyboardTitle;
  final bool obscureText;
  final bool autofocus;
  final ValueChanged<String> onAccepted;

  Future<void> _openKeyboard(BuildContext context) async {
    if (!enabled) {
      return;
    }
    final title =
        keyboardTitle ??
        decoration.labelText ??
        decoration.hintText ??
        'Escribir';
    final result = await showOnScreenKeyboard(
      context,
      title: title,
      initialValue: text,
      hintText: decoration.hintText ?? '',
      urlMode: urlMode,
      obscure: obscureText,
    );
    if (!context.mounted) {
      return;
    }
    focusNode?.requestFocus();
    if (result != null) {
      onAccepted(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final label = decoration.labelText;
    final hint = decoration.hintText ?? '';
    final fill = decoration.fillColor ?? palette.background;
    final prefix = decoration.prefixIcon;

    final field = SizedBox(
      height: 56,
      child: OutlinedButton(
        focusNode: focusNode,
        autofocus: autofocus,
        onPressed: enabled ? () => _openKeyboard(context) : null,
        style: ButtonStyle(
          alignment: Alignment.centerLeft,
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 16),
          ),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return palette.surfaceElevated;
            }
            if (states.contains(WidgetState.focused)) {
              return palette.focusSoft;
            }
            return fill;
          }),
          foregroundColor: WidgetStatePropertyAll(palette.textPrimary),
          overlayColor: const WidgetStatePropertyAll(Color(0x11FFFFFF)),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return BorderSide(color: palette.focusBorder, width: 3);
            }
            return BorderSide(color: palette.border);
          }),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        child: Row(
          children: [
            if (prefix != null) ...[
              IconTheme(
                data: IconThemeData(color: palette.textSecondary, size: 20),
                child: prefix,
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text(
                text.isEmpty
                    ? hint
                    : obscureText
                    ? '•' * text.length
                    : text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: text.isEmpty
                      ? palette.textSecondary
                      : palette.textPrimary,
                  fontSize: 15,
                  fontStyle: text.isEmpty ? FontStyle.italic : FontStyle.normal,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.keyboard_alt_outlined,
              size: 18,
              color: palette.textSecondary,
            ),
          ],
        ),
      ),
    );

    if (label == null) {
      return field;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 12, bottom: 6),
          child: Text(
            label,
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        field,
      ],
    );
  }
}
