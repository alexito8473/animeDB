

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import 'playback_session.dart';

class MiniPlayerOverlay extends StatelessWidget {
  const MiniPlayerOverlay({
    super.key,
    required this.controller,
    required this.onExpand,
  });

  final PlaybackSessionController controller;
  final ValueChanged<String> onExpand;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final session = controller.session;

        if (!controller.isVisible || session == null) {
          return const SizedBox.shrink();
        }

        final screenWidth = MediaQuery.sizeOf(context).width;
        final isTv = screenWidth >= 700;

        final width = isTv
            ? (screenWidth * 0.43).clamp(390.0, 480.0).toDouble()
            : (screenWidth - 24).clamp(0.0, 480.0).toDouble();

        return Positioned(
          right: isTv ? 36 : 12,
          bottom: isTv ? 32 : 84,
          left: isTv ? null : 12,
          child: SizedBox(
            width: width,
            child: _MiniPlayerCard(
              session: session,
              isTv: isTv,
              onPlayPause: session.engine.togglePlay,
              onExpand: () {
                controller.hide();
                onExpand(session.location);
              },
              onClose: controller.close,
            ),
          ),
        );
      },
    );
  }
}

class _MiniPlayerCard extends StatelessWidget {
  const _MiniPlayerCard({
    required this.session,
    required this.isTv,
    required this.onPlayPause,
    required this.onExpand,
    required this.onClose,
  });

  final PlaybackSession session;
  final bool isTv;
  final VoidCallback onPlayPause;
  final VoidCallback onExpand;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final request = session.request;

    final thumbnailWidth = isTv ? 132.0 : 104.0;
    final thumbnailHeight = isTv ? 78.0 : 64.0;
    final buttonSize = isTv ? 48.0 : 38.0;

    return Material(
      color: const Color(0xFF181818),
      elevation: 18,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: const Color(0xFF343434),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.35),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        padding: EdgeInsets.all(isTv ? 12 : 9),
        child: Row(
          children: [
            // MINIATURA
            ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: SizedBox(
                width: thumbnailWidth,
                height: thumbnailHeight,
                child: ColoredBox(
                  color: Colors.black,
                  child: ClipRect(
                    child: Center(
                      child: session.engine.buildSurface(),
                    ),
                  ),
                ),
              ),
            ),

            SizedBox(width: isTv ? 15 : 10),

            // INFORMACIÓN
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    request.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: isTv ? 17 : 14,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),

                  if (request.subtitle != null &&
                      request.subtitle!.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        request.subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: const Color(0xFFAAAAAA),
                          fontSize: isTv ? 13 : 11.5,
                        ),
                      ),
                    ),

                  SizedBox(height: isTv ? 10 : 6),

                  // CONTROLES
                  ValueListenableBuilder<bool>(
                    valueListenable: session.engine.playing,
                    builder: (context, playing, _) {
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // PLAY / PAUSE
                          _MiniPlayerButton(
                            label: playing ? 'Pausar' : 'Reproducir',
                            icon: playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: buttonSize,
                            iconSize: isTv ? 28 : 23,
                            background: const Color(0xFFFF0033),
                            foreground: Colors.white,
                            autofocus: true,
                            onPressed: onPlayPause,
                          ),

                          SizedBox(width: isTv ? 9 : 5),

                          // AMPLIAR
                          _MiniPlayerButton(
                            label: 'Ampliar',
                            icon: Icons.open_in_full_rounded,
                            size: buttonSize,
                            iconSize: isTv ? 22 : 19,
                            background: const Color(0xFF303030),
                            foreground: Colors.white,
                            onPressed: onExpand,
                          ),

                          SizedBox(width: isTv ? 9 : 5),

                          // CERRAR
                          _MiniPlayerButton(
                            label: 'Cerrar',
                            icon: Icons.close_rounded,
                            size: buttonSize,
                            iconSize: isTv ? 23 : 19,
                            background: const Color(0xFF303030),
                            foreground: const Color(0xFFCCCCCC),
                            onPressed: onClose,
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Botones estilo YouTube con soporte para mando D-Pad.
class _MiniPlayerButton extends StatelessWidget {
  const _MiniPlayerButton({
    required this.label,
    required this.icon,
    required this.size,
    required this.iconSize,
    required this.background,
    required this.foreground,
    required this.onPressed,
    this.autofocus = false,
  });

  final String label;
  final IconData icon;
  final double size;
  final double iconSize;
  final Color background;
  final Color foreground;
  final VoidCallback onPressed;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      button: true,
      child: IconButton(
        autofocus: autofocus,
        onPressed: onPressed,
        icon: Icon(icon),
        iconSize: iconSize,
        color: foreground,
        padding: EdgeInsets.zero,
        constraints: BoxConstraints.tightFor(
          width: size,
          height: size,
        ),
        visualDensity: VisualDensity.standard,
        style: ButtonStyle(
          backgroundColor:
          WidgetStateProperty.resolveWith<Color>((states) {
            if (states.contains(WidgetState.focused)) {
              return background.withOpacity(0.85);
            }
            if (states.contains(WidgetState.hovered)) {
              return background.withOpacity(0.75);
            }
            return background;
          }),
          side: WidgetStateProperty.resolveWith<BorderSide>((states) {
            if (states.contains(WidgetState.focused)) {
              return const BorderSide(
                color: Colors.white,
                width: 2.5,
              );
            }
            return BorderSide.none;
          }),
          shape: WidgetStateProperty.all(
            const CircleBorder(),
          ),
        ),
      ),
    );
  }
}
