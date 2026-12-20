import 'package:equatable/equatable.dart';

sealed class PlayerEvent extends Equatable {
  const PlayerEvent();

  @override
  List<Object?> get props => const [];
}

final class PlayerStarted extends PlayerEvent {
  const PlayerStarted();
}

final class PlayerRetry extends PlayerEvent {
  const PlayerRetry();
}
