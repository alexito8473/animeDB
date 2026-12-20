enum MediaCategory {
  anime,
  cartoon,
  liveAction,
  other;

  static MediaCategory fromApi(String? value) {
    return switch (value) {
      'ANIME' => MediaCategory.anime,
      'CARTOON' => MediaCategory.cartoon,
      'LIVE_ACTION' => MediaCategory.liveAction,
      'OTHER' => MediaCategory.other,
      _ => MediaCategory.other,
    };
  }

  String get apiValue => switch (this) {
    MediaCategory.anime => 'ANIME',
    MediaCategory.cartoon => 'CARTOON',
    MediaCategory.liveAction => 'LIVE_ACTION',
    MediaCategory.other => 'OTHER',
  };

  String get label => switch (this) {
    MediaCategory.anime => 'Anime',
    MediaCategory.cartoon => 'Caricatura',
    MediaCategory.liveAction => 'Live action',
    MediaCategory.other => 'Otro',
  };
}

enum MediaFormat {
  series,
  movie,
  ova,
  ona,
  special,
  short;

  static MediaFormat fromApi(String? value) {
    return switch (value) {
      'SERIES' => MediaFormat.series,
      'MOVIE' => MediaFormat.movie,
      'OVA' => MediaFormat.ova,
      'ONA' => MediaFormat.ona,
      'SPECIAL' => MediaFormat.special,
      'SHORT' => MediaFormat.short,
      _ => MediaFormat.series,
    };
  }

  String get apiValue => switch (this) {
    MediaFormat.series => 'SERIES',
    MediaFormat.movie => 'MOVIE',
    MediaFormat.ova => 'OVA',
    MediaFormat.ona => 'ONA',
    MediaFormat.special => 'SPECIAL',
    MediaFormat.short => 'SHORT',
  };

  String get label => switch (this) {
    MediaFormat.series => 'Serie',
    MediaFormat.movie => 'Película',
    MediaFormat.ova => 'OVA',
    MediaFormat.ona => 'ONA',
    MediaFormat.special => 'Especial',
    MediaFormat.short => 'Corto',
  };
}

enum MediaStatus {
  ongoing,
  finished,
  upcoming,
  cancelled;

  static MediaStatus fromApi(String? value) {
    return switch (value) {
      'ONGOING' => MediaStatus.ongoing,
      'FINISHED' => MediaStatus.finished,
      'UPCOMING' => MediaStatus.upcoming,
      'CANCELLED' => MediaStatus.cancelled,
      _ => MediaStatus.finished,
    };
  }

  String get label => switch (this) {
    MediaStatus.ongoing => 'En emisión',
    MediaStatus.finished => 'Finalizada',
    MediaStatus.upcoming => 'Próximamente',
    MediaStatus.cancelled => 'Cancelada',
  };
}

enum EpisodeStatus {
  active,
  inactive,
  upcoming;

  static EpisodeStatus fromApi(String? value) {
    return switch (value) {
      'ACTIVE' => EpisodeStatus.active,
      'INACTIVE' => EpisodeStatus.inactive,
      'UPCOMING' => EpisodeStatus.upcoming,
      _ => EpisodeStatus.active,
    };
  }
}
