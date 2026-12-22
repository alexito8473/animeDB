import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';

/// Abre el teclado en pantalla y devuelve el texto aceptado.
///
/// Devuelve `null` si el usuario cancela o cierra el teclado.
Future<String?> showOnScreenKeyboard(
  BuildContext context, {
  required String title,
  String initialValue = '',
  String hintText = '',
  bool urlMode = false,
  bool obscure = false,
}) {
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    useSafeArea: true,
    builder: (context) => OnScreenKeyboardDialog(title: title, initialValue: initialValue, hintText: hintText, urlMode: urlMode, obscure: obscure),
  );
}

/// Teclado en pantalla navegable con el D-pad.
class OnScreenKeyboardDialog extends StatefulWidget {
  const OnScreenKeyboardDialog({
    super.key,
    required this.title,
    this.initialValue = '',
    this.hintText = '',
    this.urlMode = false,
    this.obscure = false,
  });

  final String title;
  final String initialValue;
  final String hintText;
  final bool urlMode;
  final bool obscure;

  @override
  State<OnScreenKeyboardDialog> createState() => _OnScreenKeyboardDialogState();
}

enum _KeyboardPage { letters, numbers, symbols }

class _OnScreenKeyboardDialogState extends State<OnScreenKeyboardDialog> {
  static const List<String> _urlShortcuts = ['http://', 'https://', '192.168.', '.local', '/api'];

  late String _text;

  _KeyboardPage _page = _KeyboardPage.letters;

  bool _seedFocus = true;

  // Estado de mayúsculas y minúsculas.
  bool _uppercase = true;

  @override
  void initState() {
    super.initState();

    _text = widget.initialValue;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _seedFocus = false;
    });
  }

  void _insert(String value) {
    setState(() {
      _text = '$_text$value';
    });
  }

  void _backspace() {
    if (_text.isEmpty) return;

    setState(() {
      _text = _text.substring(0, _text.length - 1);
    });
  }

  void _clear() {
    if (_text.isEmpty) return;

    setState(() {
      _text = '';
    });
  }

  void _toggleCase() {
    setState(() {
      _uppercase = !_uppercase;
    });
  }

  void _close({String? result}) {
    Navigator.of(context).pop(result);
  }

  List<String> get _keys {
    return switch (_page) {
      _KeyboardPage.letters => List.generate(26, (index) {
        final letter = String.fromCharCode(65 + index);
        return _uppercase ? letter : letter.toLowerCase();
      }),
      _KeyboardPage.numbers => const ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0', '.', ':', '/', '-', '_', '@'],
      _KeyboardPage.symbols => const [
        '.',
        ':',
        '/',
        '-',
        '_',
        '~',
        '?',
        '=',
        '&',
        '%',
        '+',
        '#',
        '@',
        ',',
        ';',
        '!',
        '*',
        "'",
        '(',
        ')',
        '[',
        ']',
        '"',
      ],
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final size = MediaQuery.sizeOf(context);
    final dialogWidth = size.width < 620 ? size.width - 24 : 760.0;

    return Dialog(
      backgroundColor: palette.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: dialogWidth, maxHeight: size.height * 0.92),
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: (node, event) {
            if (event is KeyRepeatEvent) {
              return KeyEventResult.handled;
            }

            if (event is KeyDownEvent) {
              final key = event.logicalKey;

              if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.goBack || key == LogicalKeyboardKey.browserBack) {
                _close();
                return KeyEventResult.handled;
              }
            }

            return KeyEventResult.ignored;
          },
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: palette.textPrimary, fontSize: 18, fontWeight: FontWeight.w800),
                      ),
                    ),
                    Text('Usa el mando', style: TextStyle(color: palette.textSecondary, fontSize: 12)),
                  ],
                ),

                const SizedBox(height: 8),

                // Campo de texto.
                Container(
                  width: double.infinity,
                  height: 46,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: palette.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: palette.border),
                  ),
                  alignment: Alignment.centerLeft,
                  child: _text.isEmpty
                      ? Text(
                          widget.hintText.isEmpty ? 'Escribe aquí…' : widget.hintText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: palette.textSecondary, fontStyle: FontStyle.italic),
                        )
                      : SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          reverse: true,
                          child: Text(
                            widget.obscure ? '•' * _text.length : _text,
                            maxLines: 1,
                            style: TextStyle(color: palette.textPrimary, fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: 0.2),
                          ),
                        ),
                ),

                const SizedBox(height: 8),

                // Pestañas del teclado.
                Row(
                  children: [
                    _KeyboardTabButton(
                      label: 'Letras',
                      selected: _page == _KeyboardPage.letters,
                      onSelected: () => _selectPage(_KeyboardPage.letters),
                    ),
                    const SizedBox(width: 6),
                    _KeyboardTabButton(
                      label: 'Números',
                      selected: _page == _KeyboardPage.numbers,
                      onSelected: () => _selectPage(_KeyboardPage.numbers),
                    ),
                    const SizedBox(width: 6),
                    _KeyboardTabButton(
                      label: 'Símbolos',
                      selected: _page == _KeyboardPage.symbols,
                      onSelected: () => _selectPage(_KeyboardPage.symbols),
                    ),
                  ],
                ),

                // Botón para alternar mayúsculas/minúsculas.
                if (_page == _KeyboardPage.letters) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: _toggleCase,
                      icon: Icon(_uppercase ? Icons.keyboard_capslock : Icons.keyboard, size: 18),
                      label: Text(_uppercase ? 'MAYÚSCULAS' : 'minúsculas'),
                      style: _keyStyle(context),
                    ),
                  ),
                ],

                const SizedBox(height: 8),

                // Atajos de URL.
                if (widget.urlMode) ...[
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [for (final shortcut in _urlShortcuts) _KeyboardShortcutButton(label: shortcut, onSelected: () => _insert(shortcut))],
                  ),
                  const SizedBox(height: 8),
                ],

                // Teclas.
                _KeyboardGrid(keys: _keys, seedFocus: _seedFocus, onKey: _insert),

                const SizedBox(height: 6),

                // Espacio.
                SizedBox(
                  height: 42,
                  width: double.infinity,
                  child: OutlinedButton(onPressed: () => _insert(' '), style: _keyStyle(context), child: const Text('Espacio')),
                ),

                const SizedBox(height: 8),

                // Borrar y limpiar.
                Row(
                  children: [
                    Expanded(
                      child: _KeyboardActionButton(label: 'Borrar', icon: Icons.backspace_outlined, onPressed: _text.isEmpty ? null : _backspace),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _KeyboardActionButton(label: 'Limpiar', icon: Icons.clear_all, onPressed: _text.isEmpty ? null : _clear),
                    ),
                  ],
                ),

                const SizedBox(height: 6),

                // Cancelar y aceptar.
                Row(
                  children: [
                    Expanded(
                      child: _KeyboardActionButton(label: 'Cancelar', icon: Icons.close, onPressed: _close),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _KeyboardActionButton(
                        label: 'Aceptar',
                        icon: Icons.check,
                        filled: true,
                        onPressed: () => _close(result: _text),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _selectPage(_KeyboardPage page) {
    if (_page == page) return;

    setState(() {
      _page = page;
    });
  }
}

class _KeyboardGrid extends StatelessWidget {
  const _KeyboardGrid({required this.keys, required this.seedFocus, required this.onKey});

  final List<String> keys;
  final bool seedFocus;
  final ValueChanged<String> onKey;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final columns = width < 430 ? 6 : 7;

    return GridView.builder(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: keys.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: columns, mainAxisExtent: 44, crossAxisSpacing: 6, mainAxisSpacing: 6),
      itemBuilder: (context, index) {
        final key = keys[index];

        return OutlinedButton(
          autofocus: seedFocus && index == 0,
          onPressed: () => onKey(key),
          style: _keyStyle(context),
          child: Text(key, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        );
      },
    );
  }
}

class _KeyboardTabButton extends StatelessWidget {
  const _KeyboardTabButton({required this.label, required this.selected, required this.onSelected});

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return TextButton(
      onPressed: onSelected,
      style: ButtonStyle(
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 14, vertical: 8)),
        backgroundColor: WidgetStatePropertyAll(selected ? palette.accentSoft : Colors.transparent),
        foregroundColor: WidgetStatePropertyAll(selected ? palette.accent : palette.textSecondary),
        overlayColor: WidgetStatePropertyAll(palette.accentSoft),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
        textStyle: const WidgetStatePropertyAll(TextStyle(fontWeight: FontWeight.w700)),
      ),
      child: Text(label),
    );
  }
}

class _KeyboardShortcutButton extends StatelessWidget {
  const _KeyboardShortcutButton({required this.label, required this.onSelected});

  final String label;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return TextButton(
      onPressed: onSelected,
      style: ButtonStyle(
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
        backgroundColor: WidgetStatePropertyAll(palette.background),
        foregroundColor: WidgetStatePropertyAll(palette.textSecondary),
        overlayColor: WidgetStatePropertyAll(palette.accentSoft),
        side: WidgetStatePropertyAll(BorderSide(color: palette.border)),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
        textStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
      ),
      child: Text(label),
    );
  }
}

class _KeyboardActionButton extends StatelessWidget {
  const _KeyboardActionButton({required this.label, required this.icon, required this.onPressed, this.filled = false});

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final style = _keyStyle(context, filled: filled);

    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 18),
        const SizedBox(width: 6),
        Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
      ],
    );

    return SizedBox(
      height: 44,
      child: filled
          ? FilledButton(onPressed: onPressed, style: style, child: child)
          : OutlinedButton(onPressed: onPressed, style: style, child: child),
    );
  }
}

ButtonStyle _keyStyle(BuildContext context, {bool filled = false}) {
  final palette = context.palette;

  return ButtonStyle(
    padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 10)),
    backgroundColor: WidgetStateProperty.resolveWith((states) {
      if (filled) {
        return states.contains(WidgetState.disabled) ? palette.surfaceElevated : palette.accent;
      }

      if (states.contains(WidgetState.focused)) {
        return palette.focusSoft;
      }

      return palette.background;
    }),
    foregroundColor: WidgetStateProperty.resolveWith((states) {
      if (filled) {
        return states.contains(WidgetState.disabled) ? palette.textSecondary : Colors.white;
      }

      if (states.contains(WidgetState.disabled)) {
        return palette.textSecondary.withValues(alpha: 0.5);
      }

      return states.contains(WidgetState.focused) ? palette.focus : palette.textPrimary;
    }),
    overlayColor: const WidgetStatePropertyAll(Color(0x22FFFFFF)),
    side: WidgetStateProperty.resolveWith((states) {
      if (filled) {
        return BorderSide.none;
      }

      return BorderSide(
        color: states.contains(WidgetState.focused) ? palette.focusBorder : palette.border,
        width: states.contains(WidgetState.focused) ? 3 : 1,
      );
    }),
    shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
  );
}
