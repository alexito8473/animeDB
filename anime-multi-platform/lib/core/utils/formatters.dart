/// Formatea una duración como `h:mm:ss` o `m:ss`.
String formatDuration(Duration duration) {
  final totalSeconds = duration.inSeconds.clamp(0, 1 << 31);
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;

  final paddedSeconds = seconds.toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:$paddedSeconds';
  }
  return '$minutes:$paddedSeconds';
}

String formatSeconds(int? seconds) {
  if (seconds == null || seconds <= 0) {
    return '';
  }
  return formatDuration(Duration(seconds: seconds));
}

String formatMinutes(int? minutes) {
  if (minutes == null || minutes <= 0) {
    return '';
  }
  return '$minutes min';
}

String formatYearRange(int? releaseYear, int? endYear) {
  if (releaseYear == null) {
    return '';
  }
  if (endYear != null && endYear != releaseYear) {
    return '$releaseYear – $endYear';
  }
  return '$releaseYear';
}

String ageRating(int? minAge) {
  if (minAge == null) {
    return '';
  }
  return minAge == 0 ? 'Todos' : '$minAge+';
}

const _shortMonths = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

/// Formatea una fecha como `31 dic 2026`.
String formatShortDate(DateTime? date) {
  if (date == null) {
    return '';
  }
  final local = date.toLocal();
  final day = local.day.toString().padLeft(2, '0');
  final month = _shortMonths[local.month - 1];
  return '$day $month ${local.year}';
}

/// Formatea una fecha como `31 dic`, sin año.
String formatDayMonth(DateTime? date) {
  if (date == null) {
    return '';
  }
  final local = date.toLocal();
  final day = local.day.toString().padLeft(2, '0');
  final month = _shortMonths[local.month - 1];
  return '$day $month';
}

/// Etiqueta de estreno: fecha exacta, año o «Próximamente».
String pendingReleaseDateLabel(DateTime? airDate, int? releaseYear) {
  if (airDate != null) {
    final label = formatDayMonth(airDate);
    if (label.isNotEmpty) {
      return label;
    }
  }
  return releaseYear != null ? '$releaseYear' : 'Próximamente';
}
