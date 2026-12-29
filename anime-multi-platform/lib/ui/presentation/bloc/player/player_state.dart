import 'package:anime_multi_platform/ui/domain/entities/player/playback_request.dart';
import 'package:equatable/equatable.dart';

enum PlayerStatus { initial, loading, ready, failure }

class PlayerState extends Equatable {
  const PlayerState({
    this.status = PlayerStatus.initial,
    this.request,
    this.error,
    this.startAtSeconds,
  });

  final PlayerStatus status;
  final PlaybackRequest? request;
  final String? error;
  final int? startAtSeconds;

  @override
  List<Object?> get props => [status, request, error, startAtSeconds];
}
