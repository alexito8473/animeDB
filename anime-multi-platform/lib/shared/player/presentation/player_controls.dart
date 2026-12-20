import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../data/player_engine.dart';
import '../models/player_media.dart';
import '../models/subtitle_cue.dart';

const Color playerWhite = Color(0xFFF7F7FA);
const Color playerMuted = Color(0xFFB9B9C6);
const Color playerPanel = Color(0xE614141C);
const Color playerBlack = Color(0xFF000000);

/// Botón redondo pensado para el mando de Android TV.
///
/// Responde a toque, ratón y a SELECT/ENTER/ESPACIO cuando tiene el foco.
class PlayerTvButton extends StatefulWidget {
  const PlayerTvButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 56,
    this.iconSize = 28,
    this.focusNode,
    this.autofocus = false,
    this.filled = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;
  final double iconSize;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool filled;

  @override
  State<PlayerTvButton> createState() => _PlayerTvButtonState();
}

class _PlayerTvButtonState extends State<PlayerTvButton> {
  late FocusNode _focusNode;
  bool _ownsFocusNode = false;
  bool _focused = false;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    _attachFocusNode();
  }

  void _attachFocusNode() {
    _ownsFocusNode = widget.focusNode == null;
    _focusNode = widget.focusNode ?? FocusNode(debugLabel: widget.tooltip);
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(covariant PlayerTvButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      _focusNode.removeListener(_onFocusChanged);
      if (_ownsFocusNode) {
        _focusNode.dispose();
      }
      _attachFocusNode();
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    if (_ownsFocusNode) {
      _focusNode.dispose();
    }
    super.dispose();
  }

  void _onFocusChanged() {
    if (!mounted) {
      return;
    }
    setState(() => _focused = _focusNode.hasFocus);
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (widget.onPressed == null) {
      return KeyEventResult.ignored;
    }
    // Solo la pulsación inicial: mantener OK no repite la acción.
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;

    final activate =
        key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.gameButtonA;
    if (!activate) {
      return KeyEventResult.ignored;
    }
    widget.onPressed!();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final emphasized = _focused || _hovered;
    final background = !enabled
        ? Colors.black26
        : widget.filled || _focused
        ? playerWhite
        : Colors.black.withValues(alpha: 0.55);
    final foreground = !enabled
        ? Colors.white38
        : widget.filled || _focused
        ? playerBlack
        : playerWhite;

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.tooltip,
      child: Focus(
        focusNode: _focusNode,
        autofocus: widget.autofocus,
        onKeyEvent: _onKeyEvent,
        child: MouseRegion(
          cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            onTap: widget.onPressed,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 110),
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                color: background,
                shape: BoxShape.circle,
                border: Border.all(
                  color: emphasized ? playerWhite : Colors.white24,
                  width: emphasized ? 3 : 1,
                ),
                boxShadow: emphasized
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.5),
                          blurRadius: 18,
                          offset: const Offset(0, 5),
                        ),
                      ]
                    : null,
              ),
              child: Icon(
                widget.icon,
                color: foreground,
                size: widget.iconSize,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Botón rectangular con icono y etiqueta, ideal para el mando.
class PlayerActionButton extends StatefulWidget {
  const PlayerActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.focusNode,
    this.autofocus = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  State<PlayerActionButton> createState() => _PlayerActionButtonState();
}

class _PlayerActionButtonState extends State<PlayerActionButton> {
  late FocusNode _focusNode;
  bool _ownsFocusNode = false;
  bool _focused = false;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    _attach();
  }

  void _attach() {
    _ownsFocusNode = widget.focusNode == null;
    _focusNode = widget.focusNode ?? FocusNode(debugLabel: widget.label);
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(covariant PlayerActionButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      _focusNode.removeListener(_onFocusChanged);
      if (_ownsFocusNode) {
        _focusNode.dispose();
      }
      _attach();
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    if (_ownsFocusNode) {
      _focusNode.dispose();
    }
    super.dispose();
  }

  void _onFocusChanged() {
    if (!mounted) {
      return;
    }
    setState(() => _focused = _focusNode.hasFocus);
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (widget.onPressed == null) {
      return KeyEventResult.ignored;
    }
    // Solo la pulsación inicial: mantener OK no repite la acción.
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final activate =
        key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.gameButtonA;
    if (!activate) {
      return KeyEventResult.ignored;
    }
    widget.onPressed!();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final foreground = enabled
        ? (_focused ? playerBlack : playerWhite)
        : Colors.white38;

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: Focus(
        focusNode: _focusNode,
        autofocus: widget.autofocus,
        onKeyEvent: _onKeyEvent,
        child: MouseRegion(
          cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            onTap: widget.onPressed,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 110),
              width: 84,
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
              decoration: BoxDecoration(
                color: _focused
                    ? playerWhite
                    : _hovered
                    ? Colors.white.withValues(alpha: 0.14)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _focused ? playerWhite : Colors.white24,
                  width: _focused ? 2 : 1,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(widget.icon, color: foreground, size: 24),
                  const SizedBox(height: 4),
                  Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Barra superior del reproductor.
class PlayerTopBar extends StatelessWidget {
  const PlayerTopBar({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onBack,
    required this.onToggleStats,
    required this.statsVisible,
    this.backFocusNode,
    this.statsFocusNode,
  });

  final String title;
  final String? subtitle;
  final VoidCallback onBack;
  final VoidCallback onToggleStats;
  final bool statsVisible;
  final FocusNode? backFocusNode;
  final FocusNode? statsFocusNode;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 38),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xE6000000), Colors.transparent],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            PlayerTvButton(
              icon: Icons.arrow_back_rounded,
              tooltip: 'Volver',
              onPressed: onBack,
              focusNode: backFocusNode,
              size: 48,
              iconSize: 24,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: playerWhite,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  if (subtitle != null && subtitle!.trim().isNotEmpty)
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: playerMuted,
                        fontSize: 13.5,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            PlayerTvButton(
              icon: statsVisible
                  ? Icons.analytics_rounded
                  : Icons.analytics_outlined,
              tooltip: 'Estadísticas de reproducción',
              onPressed: onToggleStats,
              focusNode: statsFocusNode,
              size: 46,
              iconSize: 22,
            ),
          ],
        ),
      ),
    );
  }
}

/// Controles centrales grandes: atrás, play/pausa y adelante.
class PlayerCenterControls extends StatelessWidget {
  const PlayerCenterControls({
    super.key,
    required this.playing,
    required this.onTogglePlay,
    required this.onSeekBack,
    required this.onSeekForward,
    this.playFocusNode,
    this.backFocusNode,
    this.forwardFocusNode,
    this.visible = true,
  });

  final bool playing;
  final VoidCallback onTogglePlay;
  final VoidCallback onSeekBack;
  final VoidCallback onSeekForward;
  final FocusNode? playFocusNode;
  final FocusNode? backFocusNode;
  final FocusNode? forwardFocusNode;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 160),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FocusTraversalOrder(
              order: const NumericFocusOrder(10),
              child: PlayerTvButton(
                icon: Icons.replay_10_rounded,
                tooltip: 'Retroceder 10 segundos',
                onPressed: onSeekBack,
                focusNode: backFocusNode,
                size: 62,
                iconSize: 30,
              ),
            ),
            const SizedBox(width: 22),
            FocusTraversalOrder(
              order: const NumericFocusOrder(11),
              child: PlayerTvButton(
                icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                tooltip: playing ? 'Pausa' : 'Reproducir',
                onPressed: onTogglePlay,
                focusNode: playFocusNode,
                size: 92,
                iconSize: 48,
                filled: true,
              ),
            ),
            const SizedBox(width: 22),
            FocusTraversalOrder(
              order: const NumericFocusOrder(12),
              child: PlayerTvButton(
                icon: Icons.forward_10_rounded,
                tooltip: 'Avanzar 10 segundos',
                onPressed: onSeekForward,
                focusNode: forwardFocusNode,
                size: 62,
                iconSize: 30,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Barra inferior con progreso y accesos rápidos.
/// Barra inferior con progreso y accesos rápidos.
class PlayerBottomBar extends StatelessWidget {
  const PlayerBottomBar({
    super.key,
    required this.engine,
    required this.onSeek,
    required this.onSubtitles,
    required this.onAudio,
    required this.onSources,
    required this.onSpeed,
    required this.onMute,
    required this.volume,
    required this.onNext,
    this.subtitlesFocusNode,
    this.audioFocusNode,
    this.sourcesFocusNode,
    this.speedFocusNode,
    this.muteFocusNode,
    this.nextFocusNode,
    this.visible = true,
  });

  final PlayerEngine engine;
  final ValueChanged<Duration> onSeek;
  final VoidCallback onSubtitles;
  final VoidCallback onAudio;
  final VoidCallback onSources;
  final VoidCallback onSpeed;
  final VoidCallback onMute;
  final ValueNotifier<double> volume;
  final VoidCallback? onNext;
  final FocusNode? subtitlesFocusNode;
  final FocusNode? audioFocusNode;
  final FocusNode? sourcesFocusNode;
  final FocusNode? speedFocusNode;
  final FocusNode? muteFocusNode;
  final FocusNode? nextFocusNode;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 160),
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 40, 22, 8),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [Color(0xF0000000), Colors.transparent],
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PlayerProgressBar(engine: engine, onSeek: onSeek),
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FocusTraversalOrder(
                      order: const NumericFocusOrder(20),
                      child: PlayerActionButton(
                        icon: Icons.subtitles_outlined,
                        label: 'Subtítulos',
                        onPressed: onSubtitles,
                        focusNode: subtitlesFocusNode,
                      ),
                    ),
                    FocusTraversalOrder(
                      order: const NumericFocusOrder(21),
                      child: PlayerActionButton(
                        icon: Icons.audiotrack_outlined,
                        label: 'Audio',
                        onPressed: onAudio,
                        focusNode: audioFocusNode,
                      ),
                    ),
                    FocusTraversalOrder(
                      order: const NumericFocusOrder(22),
                      child: PlayerActionButton(
                        icon: Icons.high_quality_outlined,
                        label: 'Fuente',
                        onPressed: onSources,
                        focusNode: sourcesFocusNode,
                      ),
                    ),
                    FocusTraversalOrder(
                      order: const NumericFocusOrder(23),
                      child: PlayerActionButton(
                        icon: Icons.speed_rounded,
                        label: 'Velocidad',
                        onPressed: onSpeed,
                        focusNode: speedFocusNode,
                      ),
                    ),
                    FocusTraversalOrder(
                      order: const NumericFocusOrder(24),
                      child: ValueListenableBuilder<double>(
                        valueListenable: volume,
                        builder: (context, currentVolume, _) {
                          return PlayerActionButton(
                            icon: currentVolume <= 0
                                ? Icons.volume_off_rounded
                                : currentVolume < 50
                                ? Icons.volume_down_rounded
                                : Icons.volume_up_rounded,
                            label: currentVolume <= 0 ? 'Silencio' : 'Volumen',
                            onPressed: onMute,
                            focusNode: muteFocusNode,
                          );
                        },
                      ),
                    ),
                    if (onNext != null)
                      FocusTraversalOrder(
                        order: const NumericFocusOrder(25),
                        child: PlayerActionButton(
                          icon: Icons.skip_next_rounded,
                          label: 'Siguiente',
                          onPressed: onNext,
                          focusNode: nextFocusNode,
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
}

/// Barra de progreso con búfer. Se controla con ratón o táctil; con mando se
/// usan los botones de ±10 s para que el foco no se quede atrapado.
class PlayerProgressBar extends StatefulWidget {
  const PlayerProgressBar({
    super.key,
    required this.engine,
    required this.onSeek,
  });

  final PlayerEngine engine;
  final ValueChanged<Duration> onSeek;

  @override
  State<PlayerProgressBar> createState() => _PlayerProgressBarState();
}

class _PlayerProgressBarState extends State<PlayerProgressBar> {
  double? _dragValue;
  final FocusNode _focusNode = FocusNode(
    debugLabel: 'PlayerProgress',
    skipTraversal: true,
  );

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Duration>(
      valueListenable: widget.engine.duration,
      builder: (context, duration, _) {
        return ValueListenableBuilder<Duration>(
          valueListenable: widget.engine.position,
          builder: (context, position, _) {
            return ValueListenableBuilder<Duration>(
              valueListenable: widget.engine.buffered,
              builder: (context, buffered, _) {
                final totalMs = duration.inMilliseconds;
                final max = totalMs <= 0 ? 1.0 : totalMs.toDouble();
                final current =
                    (_dragValue ?? position.inMilliseconds.toDouble()).clamp(
                      0.0,
                      max,
                    );
                final bufferedValue = buffered.inMilliseconds.toDouble().clamp(
                  0.0,
                  max,
                );

                return RepaintBoundary(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ExcludeFocus(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 4,
                            activeTrackColor: playerWhite,
                            inactiveTrackColor: Colors.white24,
                            secondaryActiveTrackColor: Colors.white38,
                            thumbColor: playerWhite,
                            overlayColor: Colors.white24,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 7,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 18,
                            ),
                          ),
                          child: Slider(
                            focusNode: _focusNode,
                            value: current,
                            secondaryTrackValue: bufferedValue,
                            max: max,
                            onChanged: (value) =>
                                setState(() => _dragValue = value),
                            onChangeStart: (_) => setState(() {}),
                            onChangeEnd: (value) {
                              final target = Duration(
                                milliseconds: value.round(),
                              );
                              setState(() => _dragValue = null);
                              widget.onSeek(target);
                            },
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              formatDuration(
                                Duration(milliseconds: current.round()),
                              ),
                              style: const TextStyle(
                                color: playerWhite,
                                fontSize: 12.5,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            Text(
                              formatDuration(duration),
                              style: const TextStyle(
                                color: playerMuted,
                                fontSize: 12.5,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

/// Aviso breve para subir/bajar volumen o saltar en el tiempo.
class PlayerHudData {
  const PlayerHudData(this.icon, this.label);

  final IconData icon;
  final String label;
}

class PlayerHud extends StatelessWidget {
  const PlayerHud({super.key, required this.value});

  final ValueListenable<PlayerHudData?> value;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PlayerHudData?>(
      valueListenable: value,
      builder: (context, data, _) {
        return IgnorePointer(
          child: AnimatedOpacity(
            opacity: data == null ? 0 : 1,
            duration: const Duration(milliseconds: 120),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: playerPanel,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      data?.icon ?? Icons.circle,
                      color: playerWhite,
                      size: 26,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      data?.label ?? '',
                      style: const TextStyle(
                        color: playerWhite,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Panel de estadísticas del motor (fps, decodificador, frames perdidos).
class PlayerStatsPanel extends StatelessWidget {
  const PlayerStatsPanel({super.key, required this.stats});

  final ValueListenable<PlayerStats?> stats;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PlayerStats?>(
      valueListenable: stats,
      builder: (context, value, _) {
        final lines = value?.lines ?? const <String>[];
        return _panel(lines.isEmpty ? const ['Leyendo estadísticas…'] : lines);
      },
    );
  }

  Widget _panel(List<String> lines) {
    return Positioned(
      left: 18,
      top: 92,
      child: RepaintBoundary(
        child: IgnorePointer(
          child: Container(
            width: 380,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: playerPanel,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white24),
            ),
            child: DefaultTextStyle(
              style: const TextStyle(
                color: playerWhite,
                fontSize: 11.5,
                height: 1.5,
                fontFamily: 'monospace',
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [for (final line in lines) Text(line)],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Subtítulos dibujados por nosotros (funciona también con el motor nativo).
class PlayerSubtitleOverlay extends StatelessWidget {
  const PlayerSubtitleOverlay({
    super.key,
    required this.cue,
    required this.controlsVisible,
    this.scale = 1,
  });

  final ValueListenable<SubtitleCue?> cue;
  final bool controlsVisible;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 760;
    final baseSize = wide ? 30.0 : 21.0;
    final fontSize = (baseSize * scale).clamp(16.0, 54.0);

    return ValueListenableBuilder<SubtitleCue?>(
      valueListenable: cue,
      builder: (context, value, _) {
        return IgnorePointer(
          child: SafeArea(
            child: AnimatedPadding(
              duration: const Duration(milliseconds: 160),
              padding: EdgeInsets.fromLTRB(
                32,
                24,
                32,
                controlsVisible ? (wide ? 190 : 150) : 46,
              ),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 120),
                  child: value == null
                      ? const SizedBox.shrink()
                      : Container(
                          key: ValueKey(value.start),
                          constraints: const BoxConstraints(maxWidth: 1100),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            value.text,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: playerWhite,
                              fontSize: fontSize,
                              height: 1.3,
                              fontWeight: FontWeight.w600,
                              shadows: const [
                                Shadow(
                                  color: Colors.black,
                                  blurRadius: 7,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Elemento de un diálogo de selección.
class PlayerSelectionItem<T> {
  const PlayerSelectionItem({
    required this.value,
    required this.label,
    this.subtitle,
    this.selected = false,
  });

  final T value;
  final String label;
  final String? subtitle;
  final bool selected;
}

/// Diálogo oscuro, navegable con flechas y SELECT del mando.
Future<T?> showPlayerSelection<T>(
  BuildContext context, {
  required String title,
  required List<PlayerSelectionItem<T>> items,
}) {
  return showDialog<T>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.74),
    builder: (dialogContext) {
      var autofocusIndex = items.indexWhere((item) => item.selected);
      if (autofocusIndex < 0) {
        autofocusIndex = 0;
      }
      return Theme(
        data: AppTheme.dark(),
        child: Dialog(
          backgroundColor: const Color(0xFF17171F),
          insetPadding: const EdgeInsets.all(24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFF2C2C3A)),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560, maxHeight: 620),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: playerWhite,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Flexible(
                  child: FocusTraversalGroup(
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      children: [
                        for (var index = 0; index < items.length; index++)
                          _PlayerSelectionTile<T>(
                            item: items[index],
                            autofocus: index == autofocusIndex,
                            onSelected: () =>
                                Navigator.of(dialogContext)
                                    .pop(items[index].value),
                          ),
                      ],
                    ),
                  ),
                ),
                const Divider(color: Color(0xFF2C2C3A), height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      child: const Text('Cerrar'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _PlayerSelectionTile<T> extends StatefulWidget {
  const _PlayerSelectionTile({
    required this.item,
    required this.autofocus,
    required this.onSelected,
  });

  final PlayerSelectionItem<T> item;
  final bool autofocus;
  final VoidCallback onSelected;

  @override
  State<_PlayerSelectionTile<T>> createState() =>
      _PlayerSelectionTileState<T>();
}

class _PlayerSelectionTileState<T> extends State<_PlayerSelectionTile<T>> {
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
  }

  void _onFocusChanged() {
    if (!mounted) {
      return;
    }
    setState(() {});
    if (!_focusNode.hasFocus) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_focusNode.hasFocus) {
        return;
      }
      Scrollable.ensureVisible(
        context,
        alignment: 0.5,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focusNode,
      autofocus: widget.autofocus,
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent) {
          return KeyEventResult.ignored;
        }
        final key = event.logicalKey;
        if (key == LogicalKeyboardKey.select ||
            key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.space ||
            key == LogicalKeyboardKey.gameButtonA) {
          widget.onSelected();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Builder(
        builder: (context) {
          final focused = _focusNode.hasFocus;
          return GestureDetector(
            onTap: widget.onSelected,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 100),
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              decoration: BoxDecoration(
                color: focused
                    ? playerWhite
                    : widget.item.selected
                    ? const Color(0x1FE53935)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: focused ? playerWhite : Colors.transparent,
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 26,
                    child: widget.item.selected
                        ? Icon(
                            Icons.check_rounded,
                            size: 19,
                            color: focused
                                ? playerBlack
                                : const Color(0xFFE53935),
                          )
                        : null,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.item.label,
                          style: TextStyle(
                            color: focused ? playerBlack : playerWhite,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (widget.item.subtitle != null &&
                            widget.item.subtitle!.isNotEmpty)
                          Text(
                            widget.item.subtitle!,
                            style: TextStyle(
                              color: focused
                                  ? playerBlack.withValues(alpha: 0.7)
                                  : playerMuted,
                              fontSize: 12.5,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
