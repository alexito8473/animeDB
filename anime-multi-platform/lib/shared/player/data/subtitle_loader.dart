import 'dart:convert';

import 'package:dio/dio.dart';

import '../models/subtitle_cue.dart';

/// Descarga un subtítulo externo y lo convierte en una línea de tiempo.
class SubtitleLoader {
  SubtitleLoader({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  Future<SubtitleTimeline> load(Uri url) async {
    final response = await _dio.get<List<int>>(
      url.toString(),
      options: Options(
        responseType: ResponseType.bytes,
        receiveTimeout: const Duration(seconds: 15),
        sendTimeout: const Duration(seconds: 10),
        headers: const {'Accept': 'text/plain, */*'},
      ),
    );
    final bytes = response.data ?? const <int>[];
    if (bytes.isEmpty) {
      return SubtitleTimeline(const []);
    }
    final content = _decode(bytes);
    return SubtitleTimeline(SubtitleParser.parse(content));
  }

  String _decode(List<int> bytes) {
    try {
      return utf8.decode(bytes);
    } on FormatException {
      return latin1.decode(bytes);
    }
  }
}
