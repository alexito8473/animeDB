import 'package:anime_multi_platform/shared/player/models/subtitle_cue.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SubtitleParser', () {
    test('lee un SRT con índice, etiquetas y entidades', () {
      const srt =
          '\uFEFF1\r\n'
          '00:00:01,000 --> 00:00:03,500\r\n'
          '<i>Hola &amp; adiós</i>\r\n'
          '\r\n'
          '2\r\n'
          '00:00:04,250 --> 00:00:06,000\r\n'
          'Segunda línea\r\n'
          'con dos renglones\r\n';

      final cues = SubtitleParser.parse(srt);

      expect(cues, hasLength(2));
      expect(cues.first.start, const Duration(seconds: 1));
      expect(cues.first.end, const Duration(milliseconds: 3500));
      expect(cues.first.text, 'Hola & adiós');
      expect(cues.last.text, 'Segunda línea\ncon dos renglones');
    });

    test('lee WebVTT con ajustes de posición y sin índice', () {
      const vtt =
          'WEBVTT\n\n'
          '00:01.000 --> 00:02.500 align:start position:0%\n'
          'Primera\n\n'
          '00:03.000 --> 00:04.000\n'
          'Segunda\n';

      final cues = SubtitleParser.parse(vtt);

      expect(cues, hasLength(2));
      expect(cues.first.start, const Duration(seconds: 1));
      expect(cues.first.end, const Duration(milliseconds: 2500));
      expect(cues.first.text, 'Primera');
    });

    test('ignora bloques sin tiempos o con fin anterior al inicio', () {
      const srt =
          '1\n00:00:05,000 --> 00:00:02,000\nInválido\n\n'
          '2\n00:00:08,000 --> 00:00:09,000\nVálido\n';

      final cues = SubtitleParser.parse(srt);

      expect(cues, hasLength(1));
      expect(cues.single.text, 'Válido');
    });
  });

  group('SubtitleTimeline', () {
    test('encuentra el subtítulo activo con búsqueda binaria', () {
      final timeline = SubtitleTimeline(
        SubtitleParser.parse(
          '1\n00:00:01,000 --> 00:00:03,000\nUno\n\n'
          '2\n00:00:10,000 --> 00:00:12,000\nDos\n\n'
          '3\n00:00:20,000 --> 00:00:22,000\nTres\n',
        ),
      );

      expect(timeline.cueAt(const Duration(milliseconds: 500)), isNull);
      expect(timeline.cueAt(const Duration(seconds: 2))?.text, 'Uno');
      expect(timeline.cueAt(const Duration(seconds: 3)), isNull);
      expect(timeline.cueAt(const Duration(seconds: 11))?.text, 'Dos');
      expect(timeline.cueAt(const Duration(seconds: 21))?.text, 'Tres');
      expect(timeline.cueAt(const Duration(seconds: 40)), isNull);
    });

    test('una línea de tiempo vacía no falla', () {
      final timeline = SubtitleTimeline(const []);
      expect(timeline.isEmpty, isTrue);
      expect(timeline.cueAt(const Duration(seconds: 1)), isNull);
    });
  });
}
