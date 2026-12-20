/// Motor de vídeo nativo seleccionable en Android.
enum AndroidPlayerEngine { exoPlayer, mediaPlayer }

/// Instantánea inmutable de la configuración del reproductor.
///
/// Se lee al abrir la reproducción. Los cambios en Ajustes se aplican en la
/// siguiente reproducción.
class PlayerSettings {
  const PlayerSettings({
    this.matchDisplayMode = true,
    this.prefer1080p = true,
    this.showStats = false,
    this.autoPlayNext = true,
    this.bufferMb = 64,
    this.bufferSeconds = 30,
    this.androidEngine = AndroidPlayerEngine.exoPlayer,
    this.androidDecoder,
    this.subtitleScale = 1,
    this.activeMiniPlayer=false
  });

  /// Ajusta la frecuencia y la resolución de la pantalla al contenido.
  ///
  /// En Android TV pide al sistema un modo con la frecuencia del vídeo
  /// (por ejemplo 23,976 Hz) para eliminar el judder 3:2.
  final bool matchDisplayMode;

  /// Si quieres que este activo el miniPlayer al salir del player.
  final bool activeMiniPlayer;
  /// En televisores 4K, pide 1080p mientras se reproduce para aligerar la GPU.
  final bool prefer1080p;

  /// Muestra el panel de estadísticas al abrir el reproductor.
  final bool showStats;

  /// Reproduce el siguiente episodio automáticamente al terminar.
  final bool autoPlayNext;

  /// Tamaño del búfer de demuxado en MiB (solo media_kit en escritorio).
  final int bufferMb;

  /// Segundos de búfer de red en Android (solo ExoPlayer).
  final int bufferSeconds;

  /// Motor nativo de Android: ExoPlayer o MediaPlayer.
  final AndroidPlayerEngine androidEngine;

  /// Nombre exacto del decodificador que debe preferir ExoPlayer.
  ///
  /// `null` significa selección automática. MediaPlayer no permite forzarlo.
  final String? androidDecoder;

  /// Escala del texto de los subtítulos (1 = normal).
  final double subtitleScale;

  int get bufferBytes => bufferMb * 1024 * 1024;
}
