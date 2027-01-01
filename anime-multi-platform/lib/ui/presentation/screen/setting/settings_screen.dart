import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/input/input_mode_controller.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../app/theme/theme_controller.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/playback_progress_store.dart';
import '../../../../core/utils/error_messages.dart';
import '../../../../core/utils/json_utils.dart';
import '../../../../shared/player/data/pigeon/native_player.g.dart';
import '../../../../shared/player/data/player_preferences.dart';
import '../../../../shared/player/models/player_settings.dart';
import '../../../../shared/widgets/auto_scroll_on_focus.dart';
import '../../../../shared/widgets/remote_aware_text_field.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _urlController;
  final FocusNode _urlFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  bool _busy = false;
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(
      text: context.read<AppConfig>().apiBaseUrl,
    );
    FocusManager.instance.addListener(_handleFocusChange);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_handleFocusChange);
    _urlController.dispose();
    _urlFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// Mantiene visible el control enfocado con el mando.
  ///
  /// Se ignora cuando el foco está en un diálogo, menú o selector: en esos
  /// casos el scroll de Ajustes no debe moverse por detrás.
  void _handleFocusChange() {
    final focusedContext = FocusManager.instance.primaryFocus?.context;
    if (!mounted || focusedContext == null || !focusedContext.mounted) {
      return;
    }
    final settingsRoute = ModalRoute.of(context);
    final focusedRoute = ModalRoute.of(focusedContext);
    if (settingsRoute == null || focusedRoute != settingsRoute) {
      return;
    }
    if (!_scrollController.hasClients) {
      return;
    }
    final focusedScrollable = Scrollable.maybeOf(focusedContext);
    if (focusedScrollable?.position != _scrollController.position) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !focusedContext.mounted) {
        return;
      }
      if (FocusManager.instance.primaryFocus?.context != focusedContext) {
        return;
      }
      Scrollable.ensureVisible(
        focusedContext,
        alignment: 0.4,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<Uri?> _saveUrl() async {
    final config = context.read<AppConfig>();
    final raw = _urlController.text;
    Uri normalized;
    try {
      normalized = AppConfig.normalizeBaseUrl(raw);
    } on FormatException catch (error) {
      if (!mounted) {
        return null;
      }
      setState(() {
        _statusIsError = true;
        _statusMessage = error.message;
      });
      return null;
    }

    await config.updateBaseUrl(normalized.toString());
    if (!mounted) {
      return null;
    }

    final finalUrl = config.apiBaseUrl;
    if (_urlController.text != finalUrl) {
      _urlController.value = TextEditingValue(
        text: finalUrl,
        selection: TextSelection.collapsed(offset: finalUrl.length),
      );
    }
    return normalized;
  }

  Future<void> _saveOnly() async {
    final url = await _saveUrl();
    if (url == null || !mounted) {
      return;
    }
    setState(() {
      _statusMessage = 'Servidor guardado. Se usará en las próximas cargas.';
      _statusIsError = false;
    });
  }

  Future<void> _saveAndTest() async {
    if (_busy) {
      return;
    }

    final client = context.read<ApiClient>();

    setState(() {
      _busy = true;
      _statusMessage = null;
    });

    final url = await _saveUrl();
    if (url == null) {
      if (mounted) {
        setState(() => _busy = false);
      }
      return;
    }

    try {
      final response = await client.get<Map<String, dynamic>>(
        'api/media',
        queryParameters: {'page': 0, 'size': 1},
      );
      final total = asIntOrZero(response.data?['totalElements']);
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _statusIsError = false;
        _statusMessage = total == 0
            ? 'Conexión correcta, pero el catálogo está vacío.'
            : 'Conexión correcta · $total títulos publicados.';
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _statusIsError = true;
        _statusMessage = messageFromError(error);
      });
    }
  }

  /*
  Future<Uri?> _saveUrl() async {
    final config = context.read<AppConfig>();
    final raw = _urlController.text;
    Uri normalized;
    try {
      normalized = AppConfig.normalizeBaseUrl(raw);
    } on FormatException catch (error) {
      if (!mounted) {
        return null;
      }
      setState(() {
        _statusIsError = true;
        _statusMessage = error.message;
      });
      return null;
    }

    await config.updateBaseUrl(normalized.toString());
    if (!mounted) {
      return null;
    }
    _urlController.text = config.apiBaseUrl;
    return normalized;
  }
 */

  Future<void> _resetUrl() async {
    final config = context.read<AppConfig>();
    _urlController.text = AppConfig.defaultApiBaseUrl;
    setState(() {
      _statusMessage = null;
    });
    await config.updateBaseUrl(AppConfig.defaultApiBaseUrl);
    if (!mounted) {
      return;
    }
    setState(() {
      _statusIsError = false;
      _statusMessage = 'URL restaurada al valor predeterminado.';
    });
  }

  Future<void> _clearProgress() async {
    await context.read<PlaybackProgressStore>().clearAll();
    if (!mounted) {
      return;
    }
    setState(() {
      _statusIsError = false;
      _statusMessage = 'Progreso de reproducción local eliminado.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;

    return SafeArea(
      child: SingleChildScrollView(
        controller: _scrollController,
        padding: EdgeInsets.fromLTRB(wide ? 40 : 22, 22, wide ? 40 : 22, 40),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ajustes',
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Configura el servidor de AnimeDB y gestiona los datos locales.',
                  style: TextStyle(color: context.palette.textSecondary),
                ),
                const SizedBox(height: 26),
                _SettingsCard(
                  title: 'Apariencia',
                  icon: Icons.palette_outlined,
                  child: Consumer<ThemeController>(
                    builder: (context, controller, _) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Elige el tema de la aplicación. El reproductor '
                            'mantiene siempre un fondo oscuro para no deslumbrar.',
                            style: TextStyle(
                              color: context.palette.textSecondary,
                              fontSize: 13.5,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _ThemeChip(
                                label: 'Sistema',
                                icon: Icons.brightness_auto_outlined,
                                selected: controller.mode == ThemeMode.system,
                                onSelected: () =>
                                    controller.setMode(ThemeMode.system),
                              ),
                              _ThemeChip(
                                label: 'Claro',
                                icon: Icons.light_mode_outlined,
                                selected: controller.mode == ThemeMode.light,
                                onSelected: () =>
                                    controller.setMode(ThemeMode.light),
                              ),
                              _ThemeChip(
                                label: 'Oscuro',
                                icon: Icons.dark_mode_outlined,
                                selected: controller.mode == ThemeMode.dark,
                                onSelected: () =>
                                    controller.setMode(ThemeMode.dark),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          Divider(color: context.palette.border),
                          const SizedBox(height: 14),
                          Text(
                            'Modo de entrada',
                            style: TextStyle(
                              color: context.palette.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Con el mando, los campos abren un teclado '
                            'navegable. Con escritura se usa el teclado '
                            'físico o el del sistema.',
                            style: TextStyle(
                              color: context.palette.textSecondary,
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Consumer<InputModeController>(
                            builder: (context, inputMode, _) {
                              return Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  _ThemeChip(
                                    label: 'Modo mando',
                                    icon: Icons.settings_remote,
                                    selected: inputMode.isRemote,
                                    onSelected: () =>
                                        inputMode.setMode(InputMode.remote),
                                  ),
                                  _ThemeChip(
                                    label: 'Modo escritura',
                                    icon: Icons.keyboard_alt_outlined,
                                    selected: inputMode.isTyping,
                                    onSelected: () =>
                                        inputMode.setMode(InputMode.typing),
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 18),
                _SettingsCard(
                  title: 'Servidor',
                  icon: Icons.dns_outlined,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Introduce la URL de la API. Puedes usar la IP o el '
                        'nombre de tu servidor en la red local, por ejemplo '
                        'http://192.168.1.40:8080. En un dispositivo físico '
                        '«localhost» apunta al propio dispositivo, no a tu '
                        'ordenador. También se admiten direcciones https si '
                        'el servidor tiene un certificado válido.',
                        style: TextStyle(
                          color: context.palette.textSecondary,
                          fontSize: 13.5,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 16),
                      AutoScrollOnFocus(
                        focusNode: _urlFocusNode,
                        child: RemoteAwareTextField(
                          controller: _urlController,
                          focusNode: _urlFocusNode,
                          enabled: !_busy,
                          keyboardType: TextInputType.url,
                          textInputAction: TextInputAction.done,
                          keyboardTitle: 'URL base de la API',
                          urlMode: true,
                          style: TextStyle(color: context.palette.textPrimary),
                          decoration: InputDecoration(
                            labelText: 'URL base de la API',
                            hintText: 'http://localhost:8080',
                            prefixIcon: const Icon(Icons.link),
                            filled: true,
                            fillColor: context.palette.background,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: Color(0xFF2C2C3A),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          FilledButton.icon(
                            onPressed: _busy ? null : _saveAndTest,
                            icon: _busy
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.wifi_tethering),
                            label: Text(
                              _busy ? 'Comprobando…' : 'Guardar y probar',
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _busy ? null : _saveOnly,
                            icon: const Icon(Icons.save_outlined),
                            label: const Text('Guardar'),
                          ),
                          TextButton.icon(
                            onPressed: _busy ? null : _resetUrl,
                            icon: const Icon(Icons.restore),
                            label: const Text('Restaurar'),
                          ),
                        ],
                      ),
                      if (_statusMessage != null) ...[
                        const SizedBox(height: 16),
                        _StatusBanner(
                          message: _statusMessage!,
                          isError: _statusIsError,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _SettingsCard(
                  title: 'Vídeo y Android TV',
                  icon: Icons.tv_outlined,
                  child: Consumer<PlayerPreferences>(
                    builder: (context, preferences, _) {
                      final isAndroid =
                          !kIsWeb &&
                          defaultTargetPlatform == TargetPlatform.android;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ajustes pensados para el mando y para televisores. '
                            'Se aplican al abrir la siguiente reproducción.',
                            style: TextStyle(
                              color: context.palette.textSecondary,
                              fontSize: 13.5,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 6),
                          SwitchListTile.adaptive(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 10,
                            ),
                            title: const Text('Ajustar la pantalla al vídeo'),
                            subtitle: const Text(
                              'Pide a la televisión la frecuencia del contenido '
                              '(24, 25, 50 o 60 Hz) para evitar saltos en los paneos.',
                            ),
                            value: preferences.matchDisplayMode,
                            onChanged: preferences.setMatchDisplayMode,
                          ),
                          SwitchListTile.adaptive(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 10,
                            ),
                            title: const Text(
                              'Preferir 1080p en televisores 4K',
                            ),
                            subtitle: const Text(
                              'Reduce la carga de la GPU durante la reproducción. '
                              'Si tu TV no lo admite, se ignora.',
                            ),
                            value: preferences.prefer1080p,
                            onChanged: preferences.setPrefer1080p,
                          ),
                          SwitchListTile.adaptive(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 10,
                            ),
                            title: const Text('Siguiente episodio automático'),
                            subtitle: const Text(
                              'Al terminar, muestra una cuenta atrás y continúa '
                              'con el siguiente episodio.',
                            ),
                            value: preferences.autoPlayNext,
                            onChanged: preferences.setAutoPlayNext,
                          ),
                          SwitchListTile.adaptive(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 10,
                            ),
                            title: const Text('Mostrar estadísticas al abrir'),
                            subtitle: const Text(
                              'Muestra fps, decodificador, búfer y frames perdidos. '
                              'También puedes activarlo con la tecla S.',
                            ),
                            value: preferences.showStats,
                            onChanged: preferences.setShowStats,
                          ),

                          SwitchListTile.adaptive(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 10,
                            ),
                            title: const Text('Activar mini reproductor'),
                            subtitle: const Text(
                              'Cual salgas del reproductor principal tendras un mini '
                              ' reprodutor para poder seguir viendo el contenido mientras navegas por al aplicación',
                            ),
                            value: preferences.activeMiniPlayer,
                            onChanged: preferences.setActiveMiniPlayer,
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 20,
                            runSpacing: 12,
                            children: [
                              _SettingDropdown<double>(
                                label: 'Tamaño de subtítulos',
                                value: preferences.subtitleScale,
                                options: const [0.85, 1, 1.15, 1.3],
                                labelFor: (value) =>
                                    '${(value * 100).round()} %',
                                onChanged: preferences.setSubtitleScale,
                              ),
                              if (isAndroid) ...[
                                _SettingDropdown<AndroidPlayerEngine>(
                                  label: 'Motor de vídeo',
                                  value: preferences.androidEngine,
                                  options: const [
                                    AndroidPlayerEngine.exoPlayer,
                                    AndroidPlayerEngine.mediaPlayer,
                                  ],
                                  labelFor: (value) =>
                                      value == AndroidPlayerEngine.exoPlayer
                                      ? 'ExoPlayer (recomendado)'
                                      : 'MediaPlayer (compatibilidad)',
                                  onChanged: preferences.setAndroidEngine,
                                ),
                                if (preferences.androidEngine ==
                                    AndroidPlayerEngine.exoPlayer) ...[
                                  _SettingDropdown<int>(
                                    label: 'Búfer de red',
                                    value: preferences.bufferSeconds,
                                    options: const [15, 30, 60],
                                    labelFor: (value) => '$value s',
                                    onChanged: preferences.setBufferSeconds,
                                  ),
                                  _VideoDecoderSetting(
                                    preferences: preferences,
                                  ),
                                ],
                              ],
                              if (!isAndroid)
                                _SettingDropdown<int>(
                                  label: 'Búfer (escritorio)',
                                  value: preferences.bufferMb,
                                  options: const [32, 64, 128],
                                  labelFor: (value) => '$value MiB',
                                  onChanged: preferences.setBufferMb,
                                ),
                            ],
                          ),
                          if (isAndroid) ...[
                            const SizedBox(height: 10),
                            Text(
                              'ExoPlayer permite ajustar el búfer de red, '
                              'elegir el decodificador y recuperarse mejor de '
                              'los cortes. MediaPlayer es el motor clásico y '
                              'usa siempre el decodificador del sistema.',
                              style: TextStyle(
                                color: context.palette.textSecondary,
                                fontSize: 12.5,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 18),
                _SettingsCard(
                  title: 'Reproducción',
                  icon: Icons.play_circle_outline,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'La posición de cada episodio y película se guarda '
                        'solo en este dispositivo. Al terminar un vídeo, el '
                        'progreso se descarta automáticamente.',
                        style: TextStyle(
                          color: context.palette.textSecondary,
                          fontSize: 13.5,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: _clearProgress,
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Borrar progreso guardado'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _SettingsCard(
                  title: 'Acerca de',
                  icon: Icons.info_outline,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'AnimeDB · cliente multiplataforma',
                        style: TextStyle(
                          color: context.palette.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Versión 1.0.0 · Flutter, BLoC y reproductor propio. '
                        'Android usa ExoPlayer (con MediaPlayer como '
                        'alternativa); escritorio usa libmpv. Compatible con '
                        'móvil, escritorio y Android TV.',
                        style: TextStyle(
                          color: context.palette.textSecondary,
                          fontSize: 13.5,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ThemeChip extends StatelessWidget {
  const _ThemeChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      selected: selected,
      onSelected: (_) => onSelected(),
      avatar: Icon(
        icon,
        size: 18,
        color: selected
            ? context.palette.textPrimary
            : context.palette.textSecondary,
      ),
      label: Text(label),
      labelStyle: TextStyle(
        color: context.palette.textPrimary,
        fontWeight: FontWeight.w600,
      ),
      selectedColor: context.palette.accent.withValues(alpha: 0.22),
      backgroundColor: context.palette.background,
      side: BorderSide(
        color: selected ? context.palette.accent : context.palette.border,
      ),
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    );
  }
}

/// Selector de decodificador respaldado por la lista real de MediaCodec.
class _VideoDecoderSetting extends StatefulWidget {
  const _VideoDecoderSetting({required this.preferences});

  final PlayerPreferences preferences;

  @override
  State<_VideoDecoderSetting> createState() => _VideoDecoderSettingState();
}

class _VideoDecoderSettingState extends State<_VideoDecoderSetting> {
  List<NativeVideoDecoderInfo> _decoders = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final decoders = await NativePlayerHostApi().listVideoDecoders();
      if (!mounted) {
        return;
      }
      setState(() {
        _decoders = decoders
            .where((decoder) => decoder.supportedTypes.isNotEmpty)
            .toList(growable: false);
        _loading = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _error = 'No se pudo leer la lista de decodificadores.';
      });
    }
  }

  Future<void> _clearFailures() async {
    try {
      await NativePlayerHostApi().clearFailedVideoDecoders();
    } catch (_) {
      // Si el canal nativo no está disponible, recargar tampoco cambiará nada.
    }
    await _load();
  }

  String? get _current => widget.preferences.androidDecoder;

  NativeVideoDecoderInfo? get _selected {
    final current = _current;
    if (current == null) {
      return null;
    }
    for (final decoder in _decoders) {
      if (decoder.name == current) {
        return decoder;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final names = <String>{
      for (final decoder in _decoders)
        if (!decoder.alias) decoder.name,
    };
    if (names.isEmpty) {
      names.addAll(_decoders.map((decoder) => decoder.name));
    }
    final current = _current;
    if (current != null) {
      names.add(current);
    }
    final sortedNames = names.toList()..sort();
    final options = <String>['', ...sortedNames];
    final selected = _selected;
    final byName = <String, NativeVideoDecoderInfo>{
      for (final decoder in _decoders) decoder.name: decoder,
    };
    final hasFailures = _decoders.any((decoder) => decoder.failedBefore);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _SettingDropdown<String>(
              label: 'Decodificador',
              value: current ?? '',
              options: options,
              labelFor: (name) {
                if (name.isEmpty) return 'Automático';
                return byName[name]?.failedBefore == true
                    ? '$name · falló antes'
                    : name;
              },
              onChanged: widget.preferences.setAndroidDecoder,
            ),
            const SizedBox(width: 4),
            IconButton(
              onPressed: _loading ? null : _load,
              tooltip: 'Actualizar decodificadores',
              icon: const Icon(Icons.refresh),
            ),
            if (hasFailures)
              IconButton(
                onPressed: _loading ? null : _clearFailures,
                tooltip: 'Olvidar decodificadores fallidos',
                icon: const Icon(Icons.delete_sweep_outlined),
              ),
          ],
        ),
        if (_loading)
          Text(
            'Leyendo decodificadores del sistema…',
            style: TextStyle(
              color: context.palette.textSecondary,
              fontSize: 12,
            ),
          )
        else if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: context.palette.accent, fontSize: 12),
          )
        else if (selected != null)
          Text(
            '${selected.hardwareAccelerated ? 'Hardware' : 'Software'}'
            '${selected.alias ? ' · alias' : ''}'
            '${selected.failedBefore ? ' · falló antes en este dispositivo' : ''}'
            ' · ${selected.supportedTypes.join(', ')}',
            style: TextStyle(
              color: context.palette.textSecondary,
              fontSize: 12,
            ),
          )
        else
          Text(
            hasFailures
                ? 'Automático usa el mejor decodificador disponible y evita '
                      'los que fallaron antes.'
                : 'Automático usa el mejor decodificador del sistema.',
            style: TextStyle(
              color: context.palette.textSecondary,
              fontSize: 12,
            ),
          ),
      ],
    );
  }
}

class _SettingDropdown<T> extends StatelessWidget {
  const _SettingDropdown({
    required this.label,
    required this.value,
    required this.options,
    required this.labelFor,
    required this.onChanged,
  });

  final String label;
  final T value;
  final List<T> options;
  final String Function(T) labelFor;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 230,
      child: DropdownButtonFormField<T>(
        key: ValueKey(value),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: context.palette.background,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: context.palette.border),
          ),
        ),
        dropdownColor: context.palette.surface,
        items: [
          for (final option in options)
            DropdownMenuItem<T>(
              value: option,
              child: Text(
                labelFor(option),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: context.palette.textPrimary),
              ),
            ),
        ],
        onChanged: (value) {
          if (value != null) {
            onChanged(value);
          }
        },
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.palette.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.palette.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: context.palette.accent, size: 20),
                const SizedBox(width: 10),
                Text(
                  title,
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? const Color(0xFFFF8A80) : const Color(0xFF7ED9A0);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.check_circle_outline,
            color: color,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message, style: TextStyle(color: color, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}
