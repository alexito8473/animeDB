/// Un subtítulo con su intervalo de tiempo.
class SubtitleCue {
  const SubtitleCue({
    required this.start,
    required this.end,
    required this.text,
  });

  final Duration start;
  final Duration end;
  final String text;

  bool isActiveAt(Duration position) => position >= start && position < end;

  @override
  String toString() => 'SubtitleCue($start -> $end, $text)';
}

/// Convierte archivos SRT y WebVTT en una lista ordenada de subtítulos.
abstract final class SubtitleParser {
  static final RegExp _timestamp = RegExp(
    r'(?:(\d{1,2}):)?(\d{1,2}):(\d{2})[,.](\d{1,3})',
  );
  static final RegExp _arrow = RegExp(r'\s*-->\s*');
  static final RegExp _htmlTag = RegExp(r'<[^>]+>');
  static final RegExp _assTag = RegExp(r'\{\\[^}]*\}');
  static final RegExp _speakerTag = RegExp(r'^-\s*');
  static final RegExp _indexOnly = RegExp(r'^\d+$');

  static List<SubtitleCue> parse(String content) {
    final normalized = content
        .replaceAll('\uFEFF', '')
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n');
    final blocks = normalized.split(RegExp(r'\n{2,}'));
    final cues = <SubtitleCue>[];

    for (final block in blocks) {
      final lines = block
          .split('\n')
          .map((line) => line.trimRight())
          .toList(growable: false);
      if (lines.isEmpty) {
        continue;
      }

      var timeLineIndex = -1;
      for (var index = 0; index < lines.length; index++) {
        if (_arrow.hasMatch(lines[index])) {
          timeLineIndex = index;
          break;
        }
      }
      if (timeLineIndex < 0) {
        continue;
      }

      final timeLine = lines[timeLineIndex];
      final parts = timeLine.split(_arrow);
      if (parts.length < 2) {
        continue;
      }
      final start = _parseTimestamp(parts.first);
      final end = _parseTimestamp(parts[1].split(' ').first);
      if (start == null || end == null || end <= start) {
        continue;
      }

      var textLines = lines.sublist(timeLineIndex + 1);
      if (textLines.isNotEmpty && _indexOnly.hasMatch(textLines.last)) {
        textLines = textLines.sublist(0, textLines.length - 1);
      }
      final text = textLines
          .map(_cleanLine)
          .where((line) => line.isNotEmpty)
          .join('\n')
          .trim();
      if (text.isEmpty) {
        continue;
      }
      cues.add(SubtitleCue(start: start, end: end, text: text));
    }

    cues.sort((a, b) => a.start.compareTo(b.start));
    return List.unmodifiable(cues);
  }

  static String _cleanLine(String line) {
    return line
        .replaceAll(_assTag, '')
        .replaceAll(_htmlTag, '')
        .replaceAll(_speakerTag, '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .trim();
  }

  static Duration? _parseTimestamp(String raw) {
    final match = _timestamp.firstMatch(raw.trim());
    if (match == null) {
      return null;
    }
    final hours = int.tryParse(match.group(1) ?? '0') ?? 0;
    final minutes = int.tryParse(match.group(2) ?? '0') ?? 0;
    final seconds = int.tryParse(match.group(3) ?? '0') ?? 0;
    final fractionRaw = match.group(4) ?? '0';
    final millis = switch (fractionRaw.length) {
      1 => int.parse(fractionRaw) * 100,
      2 => int.parse(fractionRaw) * 10,
      _ => int.parse(fractionRaw.padRight(3, '0').substring(0, 3)),
    };
    return Duration(
      hours: hours,
      minutes: minutes,
      seconds: seconds,
      milliseconds: millis,
    );
  }
}

/// Línea de tiempo con búsqueda binaria del subtítulo activo.
class SubtitleTimeline {
  SubtitleTimeline(List<SubtitleCue> cues)
    : _cues = List.unmodifiable(cues),
      _starts = List<int>.unmodifiable(
        cues.map((cue) => cue.start.inMilliseconds),
      );

  final List<SubtitleCue> _cues;
  final List<int> _starts;

  bool get isEmpty => _cues.isEmpty;

  int get length => _cues.length;

  List<SubtitleCue> get cues => _cues;

  SubtitleCue? cueAt(Duration position) {
    if (_cues.isEmpty) {
      return null;
    }
    final ms = position.inMilliseconds;
    var low = 0;
    var high = _starts.length - 1;
    var candidate = -1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      if (_starts[mid] <= ms) {
        candidate = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    if (candidate < 0) {
      return null;
    }
    final cue = _cues[candidate];
    return cue.isActiveAt(position) ? cue : null;
  }
}
