import '../../../ui/data/repositories/account/account_repository.dart';
import '../../../ui/domain/entities/player/playback_request.dart';
import '../../../app/account/account_controller.dart';

/// Guarda en el servidor el progreso de reproducción si hay sesión de cuenta.
///
/// Los fallos de red se ignoran para no interrumpir la reproducción; el
/// progreso local sigue disponible como respaldo.
Future<void> syncPlaybackProgress({
  required AccountController accountController,
  required AccountRepository accountRepository,
  required PlaybackRequest request,
  required Duration position,
  Duration duration = Duration.zero,
  bool completed = false,
  bool markLibrary = false,
}) async {
  if (!accountController.isAuthenticated) {
    return;
  }
  if (request.mediaId == null && request.episodeId == null) {
    return;
  }
  try {
    await accountRepository.saveProgress(
      mediaId: request.mediaId,
      episodeId: request.episodeId,
      positionSeconds: position.inSeconds < 0 ? 0 : position.inSeconds,
      durationSeconds: duration > Duration.zero ? duration.inSeconds : null,
      completed: completed,
    );
    if (markLibrary) {
      accountController.markLibraryChanged();
    }
  } catch (_) {
    // Sin conexión o sesión caducada: se conserva el progreso local.
  }
}
