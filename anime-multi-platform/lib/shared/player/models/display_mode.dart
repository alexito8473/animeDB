import 'package:material_ui/material_ui.dart';

/// Modo de pantalla expuesto por Android (resolución + frecuencia).
@immutable
class DisplayModeOption {
  const DisplayModeOption({
    required this.id,
    required this.width,
    required this.height,
    required this.refreshRate,
  });

  final int id;
  final int width;
  final int height;
  final double refreshRate;

  int get pixels => width * height;

  bool get isFullHdOrLower => width <= 1920 && height <= 1080;

  DisplayModeOption copyWith({
    int? id,
    int? width,
    int? height,
    double? refreshRate,
  }) {
    return DisplayModeOption(
      id: id ?? this.id,
      width: width ?? this.width,
      height: height ?? this.height,
      refreshRate: refreshRate ?? this.refreshRate,
    );
  }

  @override
  String toString() =>
      'DisplayModeOption($id, ${width}x$height @ ${refreshRate.toStringAsFixed(3)} Hz)';

  @override
  bool operator ==(Object other) =>
      other is DisplayModeOption &&
      other.id == id &&
      other.width == width &&
      other.height == height &&
      (other.refreshRate - refreshRate).abs() < 0.001;

  @override
  int get hashCode =>
      Object.hash(id, width, height, (refreshRate * 1000).round());
}

/// Elige el modo de pantalla que mejor encaja con el contenido.
///
/// Prioriza una frecuencia que sea múltiplo/igual a los fps del vídeo
/// (24p -> 24 Hz, 25p -> 50 Hz, 30p -> 60 Hz...) y, si se pide, una
/// resolución de 1080p para aligerar la GPU en TVs 4K.
abstract final class DisplayModeSelector {
  static DisplayModeOption? select({
    required List<DisplayModeOption> modes,
    required double contentFps,
    required int videoWidth,
    required int videoHeight,
    bool prefer1080p = false,
  }) {
    final candidates = modes
        .where(
          (mode) => mode.width > 0 && mode.height > 0 && mode.refreshRate > 0,
        )
        .toList(growable: false);
    if (candidates.isEmpty) {
      return null;
    }

    final refreshCandidates = _refreshCandidates(contentFps);
    final resolutionCandidates = _resolutionCandidates(
      candidates,
      videoHeight: videoHeight,
      prefer1080p: prefer1080p,
    );

    for (final refresh in refreshCandidates) {
      final byRefresh = resolutionCandidates
          .where((mode) => _sameRefresh(mode.refreshRate, refresh))
          .toList(growable: false);
      if (byRefresh.isNotEmpty) {
        return _bestResolution(byRefresh, videoHeight: videoHeight);
      }
    }

    final target = _primaryTarget(contentFps);
    final sorted = resolutionCandidates.toList()
      ..sort((a, b) {
        final distance = (a.refreshRate - target).abs().compareTo(
          (b.refreshRate - target).abs(),
        );
        if (distance != 0) {
          return distance;
        }
        return b.pixels.compareTo(a.pixels);
      });
    return sorted.firstOrNull;
  }

  static List<DisplayModeOption> _resolutionCandidates(
    List<DisplayModeOption> modes, {
    required int videoHeight,
    required bool prefer1080p,
  }) {
    if (!prefer1080p || videoHeight > 1080) {
      return modes;
    }

    final fullHd = modes
        .where((mode) => mode.isFullHdOrLower)
        .toList(growable: false);
    if (fullHd.isNotEmpty) {
      return fullHd;
    }

    return modes;
  }

  static DisplayModeOption _bestResolution(
    List<DisplayModeOption> modes, {
    required int videoHeight,
  }) {
    final sorted = modes.toList()
      ..sort((a, b) {
        if (videoHeight > 1080) {
          return b.pixels.compareTo(a.pixels);
        }
        final aArea = a.pixels;
        final bArea = b.pixels;
        final aDistance = (aArea - 1920 * 1080).abs();
        final bDistance = (bArea - 1920 * 1080).abs();
        if (aDistance != bDistance) {
          return aDistance.compareTo(bDistance);
        }
        return bArea.compareTo(aArea);
      });
    return sorted.first;
  }

  static List<double> _refreshCandidates(double fps) {
    final normalized = _normalizeFps(fps);
    return switch (normalized) {
      23.976 => const [23.976, 24, 48, 59.94, 60, 25, 50, 30],
      24 => const [24, 23.976, 48, 60, 59.94, 25, 50, 30],
      25 => const [25, 50, 60, 59.94, 24, 23.976, 30],
      29.97 => const [29.97, 59.94, 30, 60, 25, 50, 24, 23.976],
      30 => const [30, 60, 29.97, 59.94, 25, 50, 24, 23.976],
      50 => const [50, 25, 60, 59.94, 30, 29.97, 24],
      59.94 => const [59.94, 60, 29.97, 30, 50, 25, 24],
      60 => const [60, 59.94, 30, 29.97, 50, 25, 24],
      _ =>
        normalized > 0
            ? [normalized, 60, 59.94, 50, 30, 24]
            : const [60, 59.94, 50, 30, 24],
    };
  }

  static double _primaryTarget(double fps) {
    final normalized = _normalizeFps(fps);
    if (normalized <= 0) {
      return 60;
    }
    return normalized;
  }

  static double _normalizeFps(double fps) {
    if (!fps.isFinite || fps <= 0) {
      return 0;
    }
    const known = <double>[23.976, 24, 25, 29.97, 30, 50, 59.94, 60];
    var best = known.first;
    var bestDistance = (best - fps).abs();
    for (final candidate in known.skip(1)) {
      final distance = (candidate - fps).abs();
      if (distance < bestDistance) {
        best = candidate;
        bestDistance = distance;
      }
    }
    return bestDistance <= 0.75 ? best : fps;
  }

  static bool _sameRefresh(double a, double b) => (a - b).abs() < 0.08;
}
