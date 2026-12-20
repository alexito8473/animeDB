class SubtitleTrackInfo {
  const SubtitleTrackInfo({
    required this.id,
    required this.languageCode,
    required this.label,
    required this.format,
    required this.isDefault,
    this.url,
  });

  final int id;
  final String languageCode;
  final String label;
  final String format;
  final bool isDefault;
  final Uri? url;
}

class VideoSource {
  const VideoSource({
    required this.id,
    required this.label,
    required this.sourceType,
    required this.primary,
    required this.subtitles,
    this.quality,
    this.audioLanguage,
    this.mimeType,
    this.streamUrl,
    this.durationSeconds,
    this.sizeBytes,
  });

  final int id;
  final String label;
  final String sourceType;
  final String? quality;
  final String? audioLanguage;
  final String? mimeType;
  final bool primary;
  final Uri? streamUrl;
  final int? durationSeconds;
  final int? sizeBytes;
  final List<SubtitleTrackInfo> subtitles;

  bool get isPlayable => streamUrl != null;

  String get displayLabel {
    final parts = <String>[
      if (label.trim().isNotEmpty) label.trim(),
      if (quality != null && quality!.trim().isNotEmpty) quality!.trim(),
      if (audioLanguage != null && audioLanguage!.trim().isNotEmpty)
        audioLanguage!.trim(),
    ];
    return parts.isEmpty ? 'Fuente $id' : parts.join(' · ');
  }
}
