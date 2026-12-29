import 'dart:async';
import 'dart:math' as math;

import 'package:anime_multi_platform/shared/player/data/player_preferences.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/account/account_controller.dart';
import '../../../core/storage/playback_progress_store.dart';
import '../../../core/utils/formatters.dart';
import '../../../ui/data/repositories/account/account_repository.dart';
import '../../../ui/domain/entities/media/video_source.dart';
import '../../../ui/domain/entities/player/playback_request.dart';
import '../data/player_engine.dart';
import '../data/player_engine_factory.dart';
import '../data/subtitle_loader.dart';
import '../models/player_media.dart';
import '../models/player_settings.dart';
import '../models/subtitle_cue.dart';
import 'playback_progress_sync.dart';
import 'playback_session.dart';
import 'player_controls.dart';

/// Reproductor propio, pensado primero para el mando de Android TV.
///
/// Toda la interfaz, el foco, los subtítulos y el control de reproducción son
/// nuestros. El decodificador es nativo en Android y libmpv en escritorio.
class PlayerScreen extends StatefulWidget {
  const PlayerScreen({
    super.key,
    required this.request,
    required this.settings,
    this.subtitleLoader,
    this.initialPosition,
  });

  final PlaybackRequest request;
  final PlayerSettings settings;
  final SubtitleLoader? subtitleLoader;

  /// Posición inicial explícita (por ejemplo, `?t=` al reanudar desde el
  /// inicio). Tiene prioridad sobre el progreso guardado.
  final Duration? initialPosition;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen>
    with WidgetsBindingObserver {
  late final PlayerEngine _engine;
  late final SubtitleLoader _subtitleLoader;
  late final PlaybackProgressStore _progressStore;
  late final PlaybackSessionController _sessionController;
  late final AccountController _accountController;
  late final AccountRepository _accountRepository;
  bool _handedOff = false;

  final FocusNode _rootFocusNode = FocusNode(debugLabel: 'PlayerRoot');
  final FocusNode _playFocusNode = FocusNode(debugLabel: 'PlayPause');
  final FocusNode _seekBackFocusNode = FocusNode(debugLabel: 'SeekBack');
  final FocusNode _seekForwardFocusNode = FocusNode(debugLabel: 'SeekForward');
  final FocusNode _backFocusNode = FocusNode(debugLabel: 'Back');
  final FocusNode _statsFocusNode = FocusNode(debugLabel: 'Stats');
  final FocusNode _subtitlesFocusNode = FocusNode(debugLabel: 'Subtitles');
  final FocusNode _audioFocusNode = FocusNode(debugLabel: 'Audio');
  final FocusNode _sourcesFocusNode = FocusNode(debugLabel: 'Sources');
  final FocusNode _speedFocusNode = FocusNode(debugLabel: 'Speed');
  final FocusNode _muteFocusNode = FocusNode(debugLabel: 'Mute');
  final FocusNode _nextFocusNode = FocusNode(debugLabel: 'Next');

  final ValueNotifier<PlayerHudData?> _hud = ValueNotifier(null);
  final ValueNotifier<SubtitleCue?> _activeCue = ValueNotifier(null);
  final ValueNotifier<PlayerStats?> _stats = ValueNotifier(null);
  final ValueNotifier<double> _volume = ValueNotifier(100);
  final ValueNotifier<double> _rate = ValueNotifier(1);
  final ValueNotifier<int> _autoNextRemaining = ValueNotifier(-1);
  Timer? _hideTimer;
  Timer? _saveTimer;
  Timer? _hudTimer;
  Timer? _statsTimer;
  Timer? _autoNextTimer;
  bool _loadingStats = false;
  SubtitleTimeline? _timeline;
  String? _activeExternalSubtitleUrl;
  VideoSource? _source;
  String? _error;
  bool _opening = false;
  bool _controlsVisible = true;
  bool _menuOpen = false;
  bool _completed = false;
  bool _showStats = false;
  bool _wasPlayingBeforePause = false;
  double _lastAudibleVolume = 100;

  bool get _isMobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _progressStore = context.read<PlaybackProgressStore>();
    _sessionController = context.read<PlaybackSessionController>();
    _accountController = context.read<AccountController>();
    _accountRepository = context.read<AccountRepository>();
    _subtitleLoader = widget.subtitleLoader ?? SubtitleLoader();
    final restored = _sessionController.takeFor(widget.request.resumeKey);
    if (restored != null) {
      _engine = restored.engine;
      _volume.value = restored.volume;
      _rate.value = restored.rate;
      _activeExternalSubtitleUrl = restored.externalSubtitleUrl;
      _source = widget.request.primarySource;
    } else {
      unawaited(_sessionController.closeIfNot(widget.request.resumeKey));
      _engine = createPlayerEngine(widget.settings);
    }
    _showStats = widget.settings.showStats;
    _engine.error.addListener(_onEngineError);
    _engine.completed.addListener(_onCompleted);
    _engine.playing.addListener(_onPlayingChanged);
    _engine.position.addListener(_onPositionChanged);
    if (_isMobile) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
    _saveTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_engine.playing.value) {
        _persistProgress();
      }
    });
    if (_showStats) {
      _startStatsTimer();
    }
    if (restored != null) {
      if (restored.externalSubtitleUrl != null) {
        unawaited(_restoreExternalSubtitle(restored.externalSubtitleUrl!));
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_controlsVisible || _completed) {
          return;
        }
        _playFocusNode.requestFocus();
      });
      _restartHideTimer();
    } else {
      unawaited(_initialize());
    }
  }

  Future<void> _restoreExternalSubtitle(String url) async {
    for (final source in widget.request.sources) {
      for (final subtitle in source.subtitles) {
        if (subtitle.url?.toString() == url) {
          await _loadSubtitle(subtitle);
          return;
        }
      }
    }
  }

  Future<void> _initialize() async {
    final source = widget.request.primarySource;
    if (source == null || source.streamUrl == null) {
      setState(() {
        _error = 'Este título no tiene una fuente de vídeo válida.';
      });
      return;
    }
    Duration? saved = widget.initialPosition;
    if (saved == null) {
      saved = await _progressStore.read(widget.request.resumeKey);
      if (!mounted) {
        return;
      }
      if (saved == null) {
        saved = await _loadServerResume();
        if (!mounted) {
          return;
        }
      }
    }
    await _open(source, startAt: _resolveStartPosition(source, saved));
  }

  Future<Duration?> _loadServerResume() async {
    if (!_accountController.isAuthenticated) {
      return null;
    }
    final slug = widget.request.slug;
    if (slug == null || slug.isEmpty) {
      return null;
    }
    try {
      final state = await _accountRepository.mediaState(slug);
      if (widget.request.episodeId != null) {
        final episode = state.episode(widget.request.episodeId!);
        if (episode != null &&
            !episode.completed &&
            episode.positionSeconds > 0) {
          return Duration(seconds: episode.positionSeconds);
        }
        return null;
      }
      if (state.watched) {
        return null;
      }
      if (state.positionSeconds > 0) {
        return Duration(seconds: state.positionSeconds);
      }
    } catch (_) {
      // Sin sesión válida o sin conexión: se empieza desde el principio.
    }
    return null;
  }

  Duration? _resolveStartPosition(VideoSource source, Duration? saved) {
    if (saved == null || saved < const Duration(seconds: 5)) {
      return null;
    }
    final total = source.durationSeconds;
    if (total != null &&
        total > 0 &&
        saved > Duration(seconds: total) - const Duration(seconds: 15)) {
      return null;
    }
    return saved;
  }

  Future<void> _open(VideoSource source, {Duration? startAt}) async {
    if (_opening || !mounted) {
      return;
    }
    final url = source.streamUrl;
    if (url == null) {
      setState(() {
        _error = 'Esta fuente no tiene una URL de vídeo válida.';
      });
      return;
    }

    _opening = true;
    _autoNextTimer?.cancel();
    _timeline = null;
    _activeExternalSubtitleUrl = null;
    _activeCue.value = null;
    _autoNextRemaining.value = -1;
    setState(() {
      _source = source;
      _error = null;
      _completed = false;
      _controlsVisible = true;
    });

    try {
      // Detener la lectura actual antes de abrir otra fuente: si el motor no
      // libera el medio anterior en open(), al menos deja de consumir red.
      await _engine.pause();
      if (!mounted) {
        return;
      }
      await _engine.open(url, startAt: startAt);
      if (!mounted) {
        // El motor ya fue liberado por dispose() o se liberará en él; no se
        // inicia ninguna reproducción nueva sobre una pantalla desmontada.
        return;
      }
      if (startAt != null && startAt > const Duration(seconds: 5)) {
        _showHud(
          Icons.history_rounded,
          'Reanudando desde ${formatDuration(startAt)}',
        );
      }
      final defaultSubtitle = _defaultSubtitle(source);
      if (defaultSubtitle != null) {
        await _loadSubtitle(defaultSubtitle);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_controlsVisible || _completed) {
          return;
        }
        _playFocusNode.requestFocus();
      });
      _restartHideTimer();
    } finally {
      _opening = false;
    }
  }

  SubtitleTrackInfo? _defaultSubtitle(VideoSource source) {
    for (final subtitle in source.subtitles) {
      if (subtitle.isDefault && subtitle.url != null) {
        return subtitle;
      }
    }
    return null;
  }

  void _onEngineError() {
    final message = _engine.error.value;
    if (message == null || !mounted) {
      return;
    }
    _hideTimer?.cancel();
    setState(() {
      _error = message;
      _controlsVisible = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _rootFocusNode.requestFocus();
    });
  }

  void _onCompleted() {
    if (!_engine.completed.value || !mounted) {
      return;
    }
    _hideTimer?.cancel();
    setState(() {
      _completed = true;
      _controlsVisible = true;
    });
    unawaited(_progressStore.clear(widget.request.resumeKey));
    final duration = _engine.duration.value;
    final position = _engine.position.value;
    _syncServerProgress(
      completed: true,
      markLibrary: true,
      positionOverride: duration > Duration.zero ? duration : position,
    );
    _startAutoNext();
  }

  void _onPlayingChanged() {
    if (!mounted) {
      return;
    }
    if (_engine.playing.value) {
      _restartHideTimer();
    } else {
      _hideTimer?.cancel();
      if (!_completed && _error == null && !_controlsVisible) {
        setState(() => _controlsVisible = true);
      }
    }
  }

  void _onPositionChanged() {
    final timeline = _timeline;
    if (timeline == null) {
      return;
    }
    final cue = timeline.cueAt(_engine.position.value);
    if (cue?.start != _activeCue.value?.start) {
      _activeCue.value = cue;
    }
  }

  void _startAutoNext() {
    _autoNextTimer?.cancel();
    _autoNextRemaining.value = -1;
    if (!widget.settings.autoPlayNext || !widget.request.hasNext) {
      return;
    }
    _autoNextRemaining.value = 5;
    _autoNextTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final next = _autoNextRemaining.value - 1;
      _autoNextRemaining.value = next;
      if (next <= 0) {
        timer.cancel();
        _playNext();
      }
    });
    setState(() {});
  }

  void _cancelAutoNext() {
    _autoNextTimer?.cancel();
    if (mounted) {
      _autoNextRemaining.value = -1;
    }
  }

  void _playNext() {
    final next = widget.request.nextPath;
    if (next == null || next.isEmpty) {
      return;
    }
    _persistProgress();
    unawaited(_engine.pause());
    context.pushReplacement(next);
  }

  void _replay() {
    _cancelAutoNext();
    unawaited(_engine.seek(Duration.zero));
    unawaited(_engine.play());
    setState(() {
      _completed = false;
      _error = null;
      _controlsVisible = true;
    });
    _showControls();
  }

  void _persistProgress() {
    if (!mounted || _completed) {
      return;
    }
    final position = _engine.position.value;
    final duration = _engine.duration.value;
    if (position <= Duration.zero) {
      return;
    }
    if (duration > Duration.zero &&
        position > duration - const Duration(seconds: 15)) {
      unawaited(_progressStore.clear(widget.request.resumeKey));
      _syncServerProgress();
      return;
    }
    unawaited(_progressStore.save(widget.request.resumeKey, position));
    _syncServerProgress();
  }

  void _syncServerProgress({
    bool completed = false,
    bool markLibrary = false,
    Duration? positionOverride,
  }) {
    unawaited(
      syncPlaybackProgress(
        accountController: _accountController,
        accountRepository: _accountRepository,
        request: widget.request,
        position: positionOverride ?? _engine.position.value,
        duration: _engine.duration.value,
        completed: completed,
        markLibrary: markLibrary,
      ),
    );
  }

  void _showControls({bool autoHide = true}) {
    if (!mounted) {
      return;
    }
    final wasHidden = !_controlsVisible;
    if (wasHidden) {
      setState(() => _controlsVisible = true);
    }
    if (wasHidden) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_controlsVisible) {
          return;
        }
        _playFocusNode.requestFocus();
      });
    }
    if (autoHide) {
      _restartHideTimer();
    } else {
      _hideTimer?.cancel();
    }
  }

  void _hideControls() {
    if (!mounted || _menuOpen) {
      return;
    }
    _hideTimer?.cancel();
    if (_controlsVisible) {
      setState(() => _controlsVisible = false);
    }
    _rootFocusNode.requestFocus();
  }

  void _toggleControlsFromPointer() {
    if (_controlsVisible) {
      _hideControls();
    } else {
      _showControls();
    }
  }

  /// Devuelve el foco al botón que abrió un menú.
  void _restoreFocus(FocusNode node) {
    if (!mounted || !_controlsVisible) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controlsVisible || _menuOpen) {
        return;
      }
      if (node.context != null && node.canRequestFocus) {
        node.requestFocus();
      }
    });
  }

  void _restartHideTimer() {
    _hideTimer?.cancel();
    if (!_controlsVisible ||
        !_engine.playing.value ||
        _completed ||
        _error != null ||
        _menuOpen) {
      return;
    }
    _hideTimer = Timer(const Duration(seconds: 6), _hideControls);
  }

  void _showHud(IconData icon, String label) {
    _hud.value = PlayerHudData(icon, label);
    _hudTimer?.cancel();
    _hudTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) {
        _hud.value = null;
      }
    });
  }

  void _seekBy(Duration delta) {
    final duration = _engine.duration.value;
    if (duration <= Duration.zero) {
      return;
    }
    final target = _engine.position.value + delta;
    final clamped = Duration(
      milliseconds: target.inMilliseconds
          .clamp(0, duration.inMilliseconds)
          .toInt(),
    );
    _seekTo(clamped);
  }

  void _seekTo(Duration target) {
    final duration = _engine.duration.value;
    final max = math.max(0, duration.inMilliseconds);
    final clamped = max <= 0
        ? target
        : Duration(milliseconds: target.inMilliseconds.clamp(0, max).toInt());
    unawaited(_engine.seek(clamped));
    _showHud(
      Icons.fast_forward_rounded,
      '${formatDuration(clamped)} / ${formatDuration(duration)}',
    );
  }

  void _toggleMute() {
    if (_volume.value > 0) {
      _lastAudibleVolume = _volume.value;
      _volume.value = 0;
      unawaited(_engine.setVolume(0));
      _showHud(Icons.volume_off_rounded, 'Silencio');
    } else {
      final value = _lastAudibleVolume <= 0 ? 100.0 : _lastAudibleVolume;
      _volume.value = value;
      unawaited(_engine.setVolume(value));
      _showHud(Icons.volume_up_rounded, 'Volumen ${value.round()}%');
    }
  }

  Future<void> _setRate(double rate) async {
    _rate.value = rate;
    await _engine.setRate(rate);
    _showHud(Icons.speed_rounded, 'Velocidad ${_rateLabel(rate)}');
  }

  String _rateLabel(double rate) {
    if (rate == rate.roundToDouble()) {
      return '${rate.toInt()}x';
    }
    return '${rate.toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '')}x';
  }

  void _toggleStats() {
    setState(() => _showStats = !_showStats);
    if (_showStats) {
      _startStatsTimer();
      _loadStats();
    } else {
      _statsTimer?.cancel();
      _stats.value = null;
    }
    _showControls();
  }

  void _startStatsTimer() {
    _statsTimer?.cancel();
    _statsTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      unawaited(_loadStats());
    });
  }

  Future<void> _loadStats() async {
    if (_loadingStats || !_showStats || !mounted) {
      return;
    }
    _loadingStats = true;
    try {
      final stats = await _engine.readStats();
      if (!mounted || !_showStats) {
        return;
      }
      _stats.value = stats;
    } finally {
      _loadingStats = false;
    }
  }

  Future<void> _openSources() async {
    final sources = widget.request.sources
        .where((source) => source.streamUrl != null)
        .toList(growable: false);
    if (sources.length <= 1) {
      _showHud(Icons.info_outline_rounded, 'Solo hay una fuente disponible');
      return;
    }
    _menuOpen = true;
    _hideTimer?.cancel();
    final selected = await showPlayerSelection<VideoSource>(
      context,
      title: 'Calidad y fuente',
      items: [
        for (final source in sources)
          PlayerSelectionItem<VideoSource>(
            value: source,
            label: source.displayLabel,
            subtitle: _sourceSubtitle(source),
            selected: source.id == _source?.id,
          ),
      ],
    );
    _menuOpen = false;
    if (!mounted) {
      return;
    }
    _restartHideTimer();
    if (selected == null || selected.id == _source?.id) {
      _restoreFocus(_sourcesFocusNode);
      return;
    }
    final resume = _engine.position.value;
    _persistProgress();
    await _open(selected, startAt: resume);
  }

  String? _sourceSubtitle(VideoSource source) {
    final parts = <String>[];
    if (source.sourceType.trim().isNotEmpty) {
      parts.add(source.sourceType);
    }
    if (source.audioLanguage != null && source.audioLanguage!.isNotEmpty) {
      parts.add('Audio ${source.audioLanguage}');
    }
    return parts.isEmpty ? null : parts.join(' · ');
  }

  Future<void> _openSubtitles() async {
    final embedded = _engine.subtitleTracks.value;
    final external = _externalSubtitles();
    final items = <PlayerSelectionItem<String>>[
      PlayerSelectionItem<String>(
        value: 'off',
        label: 'Desactivados',
        selected:
            _activeExternalSubtitleUrl == null &&
            _timeline == null &&
            _engine.selectedSubtitleTrackId.value == null,
      ),
      for (final subtitle in external)
        PlayerSelectionItem<String>(
          value: 'external:${subtitle.url}',
          label: _externalSubtitleLabel(subtitle),
          subtitle: 'Archivo externo',
          selected: _activeExternalSubtitleUrl == subtitle.url.toString(),
        ),
      for (final track in embedded)
        PlayerSelectionItem<String>(
          value: 'embedded:${track.id}',
          label: track.label,
          subtitle: track.language == null ? 'Pista integrada' : null,
          selected: _engine.selectedSubtitleTrackId.value == track.id,
        ),
    ];

    if (items.length == 1) {
      _showHud(Icons.subtitles_off_outlined, 'No hay subtítulos disponibles');
      return;
    }

    _menuOpen = true;
    _hideTimer?.cancel();
    final selected = await showPlayerSelection<String>(
      context,
      title: 'Subtítulos',
      items: items,
    );
    _menuOpen = false;
    if (!mounted) {
      return;
    }
    _restartHideTimer();
    _restoreFocus(_subtitlesFocusNode);
    if (selected == null) {
      return;
    }
    if (selected == 'off') {
      _timeline = null;
      _activeCue.value = null;
      _activeExternalSubtitleUrl = null;
      unawaited(_engine.selectSubtitleTrack(null));
      _showHud(Icons.subtitles_off_outlined, 'Subtítulos desactivados');
      return;
    }
    if (selected.startsWith('external:')) {
      final url = Uri.tryParse(selected.substring('external:'.length));
      if (url == null) {
        return;
      }
      for (final subtitle in external) {
        if (subtitle.url.toString() == url.toString()) {
          await _loadSubtitle(subtitle);
          return;
        }
      }
      return;
    }
    if (selected.startsWith('embedded:')) {
      final id = selected.substring('embedded:'.length);
      _timeline = null;
      _activeCue.value = null;
      _activeExternalSubtitleUrl = null;
      await _engine.selectSubtitleTrack(id);
      _showHud(Icons.subtitles_outlined, 'Subtítulo integrado activado');
    }
  }

  List<SubtitleTrackInfo> _externalSubtitles() {
    final seen = <String>{};
    final result = <SubtitleTrackInfo>[];
    for (final source in widget.request.sources) {
      for (final subtitle in source.subtitles) {
        final url = subtitle.url;
        if (url == null) {
          continue;
        }
        if (seen.add(url.toString())) {
          result.add(subtitle);
        }
      }
    }
    return result;
  }

  String _externalSubtitleLabel(SubtitleTrackInfo subtitle) {
    final language = subtitle.languageCode.trim();
    final label = subtitle.label.trim();
    if (label.isEmpty) {
      return language.isEmpty ? 'Subtítulos externos' : language;
    }
    if (language.isEmpty) {
      return label;
    }
    return '$label · ${language.toUpperCase()}';
  }

  Future<void> _loadSubtitle(SubtitleTrackInfo subtitle) async {
    final url = subtitle.url;
    if (url == null) {
      return;
    }
    _showHud(Icons.downloading_rounded, 'Cargando subtítulos…');
    try {
      final timeline = await _subtitleLoader.load(url);
      if (!mounted) {
        return;
      }
      _timeline = timeline;
      _activeExternalSubtitleUrl = url.toString();
      _activeCue.value = timeline.cueAt(_engine.position.value);
      unawaited(_engine.selectSubtitleTrack(null));
      if (timeline.isEmpty) {
        _showHud(
          Icons.subtitles_off_outlined,
          'El archivo de subtítulos está vacío',
        );
      } else {
        _showHud(
          Icons.subtitles_outlined,
          'Subtítulos ${subtitle.languageCode.toUpperCase()} activados',
        );
      }
    } catch (exception) {
      if (mounted) {
        _showHud(
          Icons.error_outline_rounded,
          'No se pudieron cargar los subtítulos',
        );
      }
      debugPrint('PlayerScreen: subtítulos: $exception');
    }
  }

  Future<void> _openAudio() async {
    final tracks = _engine.audioTracks.value;
    _menuOpen = true;
    _hideTimer?.cancel();
    final selected = await showPlayerSelection<String>(
      context,
      title: 'Pista de audio',
      items: [
        PlayerSelectionItem<String>(
          value: 'auto',
          label: 'Pista predeterminada',
          selected:
              _engine.selectedAudioTrackId.value == null ||
              _engine.selectedAudioTrackId.value == 'auto',
        ),
        for (final track in tracks)
          PlayerSelectionItem<String>(
            value: track.id,
            label: track.label,
            subtitle: track.language?.toUpperCase(),
            selected: _engine.selectedAudioTrackId.value == track.id,
          ),
      ],
    );
    _menuOpen = false;
    if (!mounted) {
      return;
    }
    _restartHideTimer();
    _restoreFocus(_audioFocusNode);
    if (selected == null) {
      return;
    }
    await _engine.selectAudioTrack(selected);
    _showHud(Icons.audiotrack_outlined, 'Pista de audio cambiada');
  }

  Future<void> _openSpeed() async {
    const speeds = <double>[0.5, 0.75, 1, 1.25, 1.5, 2];
    _menuOpen = true;
    _hideTimer?.cancel();
    final selected = await showPlayerSelection<double>(
      context,
      title: 'Velocidad de reproducción',
      items: [
        for (final speed in speeds)
          PlayerSelectionItem<double>(
            value: speed,
            label: _rateLabel(speed),
            selected: (_rate.value - speed).abs() < 0.01,
          ),
      ],
    );
    _menuOpen = false;
    if (!mounted) {
      return;
    }
    _restartHideTimer();
    _restoreFocus(_speedFocusNode);
    if (selected != null) {
      await _setRate(selected);
    }
  }

  Future<void> _confirmExit() async {
    _persistProgress();
    if (!_completed &&
        _error == null &&
        _source != null &&
        context.read<PlayerPreferences>().activeMiniPlayer) {
      _handOffToMiniPlayer();
    }
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  String _playerLocation() {
    try {
      return GoRouterState.of(context).uri.toString();
    } catch (_) {
      final key = widget.request.resumeKey;
      if (key.startsWith('episode:')) {
        final parts = key.split(':');
        if (parts.length == 4) {
          return '/watch/${parts[1]}/${parts[2]}/${parts[3]}';
        }
      } else if (key.startsWith('movie:')) {
        return '/watch/${key.substring('movie:'.length)}';
      }
      return '/';
    }
  }

  void _handOffToMiniPlayer() {
    final location = _playerLocation();
    _handedOff = true;
    _sessionController.handOff(
      PlaybackSession(
        engine: _engine,
        request: widget.request,
        location: location,
        externalSubtitleUrl: _activeExternalSubtitleUrl,
        volume: _volume.value,
        rate: _rate.value,
        onProgress: (position, duration, completed) => syncPlaybackProgress(
          accountController: _accountController,
          accountRepository: _accountRepository,
          request: widget.request,
          position: position,
          duration: duration,
          completed: completed,
          markLibrary: completed,
        ),
      ),
    );
  }

  void _handleBack() {
    unawaited(_confirmExit());
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) {
      return KeyEventResult.ignored;
    }
    final down = event is KeyDownEvent;
    final repeat = event is KeyRepeatEvent;
    if (!down && !repeat) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;

    if (_controlsVisible) {
      _restartHideTimer();
    }

    if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.goBack) {
      if (down) {
        _handleBack();
      }
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.mediaPlayPause) {
      if (down) {
        _togglePlayPause();
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.mediaRewind) {
      _seekBy(const Duration(seconds: -10));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.mediaFastForward) {
      _seekBy(const Duration(seconds: 10));
      return KeyEventResult.handled;
    }

    if (down && key == LogicalKeyboardKey.keyM) {
      _toggleMute();
      return KeyEventResult.handled;
    }
    if (down && key == LogicalKeyboardKey.keyS) {
      _toggleStats();
      return KeyEventResult.handled;
    }
    if (down && key == LogicalKeyboardKey.keyC) {
      unawaited(_openSubtitles());
      return KeyEventResult.handled;
    }

    if (down && key.keyLabel.length == 1) {
      final digit = int.tryParse(key.keyLabel);
      if (digit != null && digit >= 0 && digit <= 9) {
        final duration = _engine.duration.value;
        if (duration > Duration.zero) {
          _seekTo(
            Duration(
              milliseconds: (duration.inMilliseconds * digit / 10).round(),
            ),
          );
          return KeyEventResult.handled;
        }
      }
    }

    // Con un botón enfocado, las teclas deben llegar a ese botón (y a los
    // atajos estándar de Flutter); el reproductor solo actúa cuando tiene
    // el foco raíz.
    if (!node.hasPrimaryFocus) {
      return KeyEventResult.ignored;
    }

    final activate =
        key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.gameButtonA;
    if (activate) {
      // Mantener OK pulsado no debe abrir/cerrar los controles en bucle.
      if (!down) {
        return KeyEventResult.handled;
      }
      if (!_controlsVisible) {
        _showControls();
      } else {
        _togglePlayPause();
      }
      return KeyEventResult.handled;
    }

    if (!_controlsVisible) {
      // Arriba/abajo no hacen nada; el panel se abre con OK.
      if (key == LogicalKeyboardKey.arrowUp ||
          key == LogicalKeyboardKey.arrowDown) {
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowLeft) {
        _seekBy(const Duration(seconds: -10));
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowRight) {
        _seekBy(const Duration(seconds: 10));
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (key == LogicalKeyboardKey.arrowLeft) {
      _seekBy(const Duration(seconds: -10));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      _seekBy(const Duration(seconds: 10));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown) {
      return KeyEventResult.ignored;
    }

    return KeyEventResult.ignored;
  }

  void _togglePlayPause() {
    if (_error != null) {
      return;
    }
    if (_completed) {
      _replay();
      return;
    }
    unawaited(_engine.togglePlay());
    _showControls();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _wasPlayingBeforePause = _engine.playing.value;
      if (_wasPlayingBeforePause) {
        unawaited(_engine.pause());
      }
      _persistProgress();
    } else if (state == AppLifecycleState.resumed &&
        _wasPlayingBeforePause &&
        !_completed) {
      _wasPlayingBeforePause = false;
      unawaited(_engine.play());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hideTimer?.cancel();
    _saveTimer?.cancel();
    _hudTimer?.cancel();
    _statsTimer?.cancel();
    _autoNextTimer?.cancel();
    _persistProgress();
    _engine.error.removeListener(_onEngineError);
    _engine.completed.removeListener(_onCompleted);
    _engine.playing.removeListener(_onPlayingChanged);
    _engine.position.removeListener(_onPositionChanged);
    _autoNextRemaining.dispose();
    if (_isMobile) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    if (_handedOff) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _sessionController.show();
      });
    } else {
      unawaited(_engine.dispose());
    }
    _rootFocusNode.dispose();
    _playFocusNode.dispose();
    _seekBackFocusNode.dispose();
    _seekForwardFocusNode.dispose();
    _backFocusNode.dispose();
    _statsFocusNode.dispose();
    _subtitlesFocusNode.dispose();
    _audioFocusNode.dispose();
    _sourcesFocusNode.dispose();
    _speedFocusNode.dispose();
    _muteFocusNode.dispose();
    _nextFocusNode.dispose();
    _hud.dispose();
    _activeCue.dispose();
    _stats.dispose();
    _volume.dispose();
    _rate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_controlsVisible,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          return;
        }
        _hideControls();
      },
      child: Scaffold(
        backgroundColor: playerBlack,
        body: Focus(
          focusNode: _rootFocusNode,
          autofocus: true,
          onKeyEvent: _handleKeyEvent,
          child: FocusTraversalGroup(
            policy: OrderedTraversalPolicy(),
            child: MouseRegion(
              onHover: (_) {
                if (!_controlsVisible) {
                  _showControls();
                }
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(child: _buildVideo()),
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _toggleControlsFromPointer,
                      onDoubleTap: _togglePlayPause,
                      child: const SizedBox.expand(),
                    ),
                  ),
                  RepaintBoundary(
                    child: PlayerSubtitleOverlay(
                      cue: _activeCue,
                      controlsVisible: _controlsVisible,
                      scale: widget.settings.subtitleScale,
                    ),
                  ),
                  RepaintBoundary(child: _buildBuffering()),
                  if (_controlsVisible && !_completed && _error == null)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: FocusTraversalOrder(
                        order: const NumericFocusOrder(1),
                        child: PlayerTopBar(
                          title: widget.request.title,
                          subtitle: widget.request.subtitle,
                          onBack: _handleBack,
                          onToggleStats: _toggleStats,
                          statsVisible: _showStats,
                          backFocusNode: _backFocusNode,
                          statsFocusNode: _statsFocusNode,
                        ),
                      ),
                    ),
                  if (_controlsVisible && !_completed && _error == null)
                    Center(
                      child: PlayerCenterControls(
                        playing: _engine.playing.value,
                        onTogglePlay: _togglePlayPause,
                        onSeekBack: () => _seekBy(const Duration(seconds: -10)),
                        onSeekForward: () =>
                            _seekBy(const Duration(seconds: 10)),
                        playFocusNode: _playFocusNode,
                        backFocusNode: _seekBackFocusNode,
                        forwardFocusNode: _seekForwardFocusNode,
                      ),
                    ),
                  if (_controlsVisible && !_completed && _error == null)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: PlayerBottomBar(
                        engine: _engine,
                        onSeek: _seekTo,
                        onSubtitles: () => unawaited(_openSubtitles()),
                        onAudio: () => unawaited(_openAudio()),
                        onSources: () => unawaited(_openSources()),
                        onSpeed: () => unawaited(_openSpeed()),
                        onMute: _toggleMute,
                        volume: _volume,
                        onNext: widget.request.hasNext ? _playNext : null,
                        subtitlesFocusNode: _subtitlesFocusNode,
                        audioFocusNode: _audioFocusNode,
                        sourcesFocusNode: _sourcesFocusNode,
                        speedFocusNode: _speedFocusNode,
                        muteFocusNode: _muteFocusNode,
                        nextFocusNode: _nextFocusNode,
                      ),
                    ),
                  if (_showStats) PlayerStatsPanel(stats: _stats),
                  RepaintBoundary(child: PlayerHud(value: _hud)),
                  if (_error != null)
                    _PlayerErrorOverlay(
                      message: _error!,
                      onRetry: () {
                        final source = _source;
                        if (source != null) {
                          unawaited(
                            _open(source, startAt: _engine.position.value),
                          );
                        }
                      },
                      onBack: () => unawaited(_confirmExit()),
                    ),
                  if (_completed)
                    _CompletedOverlay(
                      hasNext: widget.request.hasNext,
                      autoNextRemaining: _autoNextRemaining,
                      onReplay: _replay,
                      onNext: _playNext,
                      onStay: _cancelAutoNext,
                      onBack: () => unawaited(_confirmExit()),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVideo() {
    return ValueListenableBuilder<PlayerVideoSize?>(
      valueListenable: _engine.videoSize,
      builder: (context, size, _) {
        // El árbol se mantiene estable (Center > AspectRatio > superficie)
        // para que la PlatformView de Android no se recree al llegar el
        // tamaño real del vídeo.
        final ratio = size != null && size.isValid ? size.aspectRatio : 16 / 9;
        return Center(
          child: AspectRatio(aspectRatio: ratio, child: _engine.buildSurface()),
        );
      },
    );
  }

  Widget _buildBuffering() {
    return ValueListenableBuilder<bool>(
      valueListenable: _engine.buffering,
      builder: (context, buffering, _) {
        if (!buffering || _error != null || _completed) {
          return const SizedBox.shrink();
        }
        return Center(
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.45),
              shape: BoxShape.circle,
            ),
            child: const CircularProgressIndicator(
              color: Color(0xFFE53935),
              strokeWidth: 3,
            ),
          ),
        );
      },
    );
  }
}

class _PlayerErrorOverlay extends StatelessWidget {
  const _PlayerErrorOverlay({
    required this.message,
    required this.onRetry,
    required this.onBack,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: ColoredBox(
        color: const Color(0xF009090D),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: playerMuted,
                    size: 56,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: playerWhite,
                      height: 1.5,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    alignment: WrapAlignment.center,
                    children: [
                      FilledButton.icon(
                        autofocus: true,
                        onPressed: onRetry,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Reintentar'),
                      ),
                      OutlinedButton.icon(
                        onPressed: onBack,
                        icon: const Icon(Icons.arrow_back_rounded),
                        label: const Text('Volver'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CompletedOverlay extends StatelessWidget {
  const _CompletedOverlay({
    required this.hasNext,
    required this.autoNextRemaining,
    required this.onReplay,
    required this.onNext,
    required this.onStay,
    required this.onBack,
  });

  final bool hasNext;
  final ValueNotifier<int> autoNextRemaining;
  final VoidCallback onReplay;
  final VoidCallback onNext;
  final VoidCallback onStay;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: ColoredBox(
        color: const Color(0xB3000000),
        child: Center(
          child: Container(
            margin: const EdgeInsets.all(24),
            padding: const EdgeInsets.all(26),
            constraints: const BoxConstraints(maxWidth: 520),
            decoration: BoxDecoration(
              color: playerPanel,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFF2C2C3A)),
            ),
            child: ValueListenableBuilder<int>(
              valueListenable: autoNextRemaining,
              builder: (context, remaining, _) {
                final counting = hasNext && remaining > 0;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      counting
                          ? Icons.skip_next_rounded
                          : Icons.check_circle_outline_rounded,
                      color: const Color(0xFFE53935),
                      size: 48,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      counting
                          ? 'Siguiente episodio en $remaining s'
                          : 'Reproducción finalizada',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: playerWhite,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      alignment: WrapAlignment.center,
                      children: [
                        if (hasNext)
                          FilledButton.icon(
                            autofocus: true,
                            onPressed: onNext,
                            icon: const Icon(Icons.skip_next_rounded),
                            label: const Text('Ver siguiente'),
                          )
                        else
                          FilledButton.icon(
                            autofocus: true,
                            onPressed: onReplay,
                            icon: const Icon(Icons.replay_rounded),
                            label: const Text('Volver a ver'),
                          ),
                        if (counting)
                          OutlinedButton.icon(
                            onPressed: onStay,
                            icon: const Icon(Icons.close_rounded),
                            label: const Text('Quedarme aquí'),
                          )
                        else if (hasNext)
                          OutlinedButton.icon(
                            onPressed: onReplay,
                            icon: const Icon(Icons.replay_rounded),
                            label: const Text('Volver a ver'),
                          ),
                        TextButton.icon(
                          onPressed: onBack,
                          icon: const Icon(Icons.arrow_back_rounded),
                          label: const Text('Salir'),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
