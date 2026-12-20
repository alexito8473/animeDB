import 'package:equatable/equatable.dart';

sealed class MediaDetailEvent extends Equatable {
  const MediaDetailEvent();

  @override
  List<Object?> get props => const [];
}

final class MediaDetailStarted extends MediaDetailEvent {
  const MediaDetailStarted(this.slug);

  final String slug;

  @override
  List<Object?> get props => [slug];
}

final class MediaDetailSeasonSelected extends MediaDetailEvent {
  const MediaDetailSeasonSelected(this.seasonNumber);

  final int seasonNumber;

  @override
  List<Object?> get props => [seasonNumber];
}

final class MediaDetailRetry extends MediaDetailEvent {
  const MediaDetailRetry();
}

final class MediaDetailSeasonRetry extends MediaDetailEvent {
  const MediaDetailSeasonRetry();
}
