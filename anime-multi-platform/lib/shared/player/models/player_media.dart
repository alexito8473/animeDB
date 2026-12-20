import 'dart:ui' show Size;

/// Tipo de pista de audio o subtítulos.
enum PlayerTrackType { audio, subtitle }

/// Pista de audio o subtítulos expuesta por el motor de reproducción.
class PlayerTrack {
  const PlayerTrack({
    required this.id,
    required this.type,
    required this.label,
    this.language,
    this.selected = false,
  });

  final String id;
  final PlayerTrackType type;
  final String label;
  final String? language;
  final bool selected;

  PlayerTrack copyWith({bool? selected}) => PlayerTrack(
    id: id,
    type: type,
    label: label,
    language: language,
    selected: selected ?? this.selected,
  );

  String get displayLabel {
    final code = language?.trim();
    if (code == null || code.isEmpty) {
      return label;
    }
    return '$label · ${code.toUpperCase()}';
  }
}

/// Tamaño del vídeo en píxeles.
class PlayerVideoSize {
  const PlayerVideoSize(this.width, this.height);

  final int width;
  final int height;

  double get aspectRatio {
    if (width <= 0 || height <= 0) {
      return 16 / 9;
    }
    return width / height;
  }

  Size get toSize => Size(width.toDouble(), height.toDouble());

  bool get isValid => width > 0 && height > 0;
}

/// Muestra de diagnóstico del motor de reproducción.
class PlayerStats {
  const PlayerStats({
    this.containerFps,
    this.displayFps,
    this.decoder,
    this.codec,
    this.droppedFrames,
    this.decodedDroppedFrames,
    this.mistimedFrames,
    this.bufferedPercent,
    this.cacheSeconds,
    this.avSyncSeconds,
    this.bandwidthKbps,
    this.videoSize,
    this.renderer,
    this.requestedEngine,
    this.activeEngine,
  });

  final double? containerFps;
  final double? displayFps;
  final String? decoder;
  final String? codec;
  final int? droppedFrames;
  final int? decodedDroppedFrames;
  final int? mistimedFrames;
  final double? bufferedPercent;
  final double? cacheSeconds;
  final double? avSyncSeconds;
  final double? bandwidthKbps;
  final PlayerVideoSize? videoSize;
  final String? renderer;
  final String? requestedEngine;
  final String? activeEngine;

  List<String> get lines {
    final result = <String>[];
    if (videoSize != null && videoSize!.isValid) {
      result.add(
        '${videoSize!.width}x${videoSize!.height}'
        '${codec == null ? '' : ' · ${codec!}'}',
      );
    } else if (codec != null) {
      result.add(codec!);
    }
    if (containerFps != null || displayFps != null) {
      result.add(
        'contenido ${_fps(containerFps)} fps · '
        'pantalla ${_fps(displayFps)} Hz',
      );
    }
    if (requestedEngine != null || activeEngine != null) {
      result.add(
        'motor solicitado ${requestedEngine ?? '?'}'
        '${activeEngine == null ? '' : ' · activo $activeEngine'}',
      );
    }
    if (decoder != null || renderer != null) {
      result.add(
        'decodificador ${decoder ?? '?'}'
        '${renderer == null ? '' : ' · $renderer'}',
      );
    }
    if (droppedFrames != null ||
        decodedDroppedFrames != null ||
        mistimedFrames != null) {
      result.add(
        'drop ${droppedFrames ?? '?'} · '
        'dec ${decodedDroppedFrames ?? '?'} · '
        'mistimed ${mistimedFrames ?? '?'}',
      );
    }
    if (bufferedPercent != null || cacheSeconds != null) {
      result.add(
        'buffer ${bufferedPercent?.toStringAsFixed(0) ?? '?'}%'
        '${cacheSeconds == null ? '' : ' · caché ${cacheSeconds!.toStringAsFixed(1)} s'}',
      );
    }
    if (bandwidthKbps != null && bandwidthKbps! > 0) {
      result.add('red ${(bandwidthKbps! / 1000).toStringAsFixed(1)} Mbps');
    }
    if (avSyncSeconds != null) {
      result.add('avsync ${avSyncSeconds!.toStringAsFixed(3)} s');
    }
    return result;
  }

  static String _fps(double? value) {
    if (value == null || !value.isFinite || value <= 0) {
      return '?';
    }
    return value.toStringAsFixed(value >= 100 ? 0 : 2);
  }
}
