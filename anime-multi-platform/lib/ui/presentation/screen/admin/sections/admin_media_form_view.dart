import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/core/utils/error_messages.dart';
import 'package:anime_multi_platform/ui/data/models/admin/admin_models.dart';
import 'package:anime_multi_platform/ui/data/repositories/admin/admin_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../widgets/admin_widgets.dart';

/// Formulario de creación y edición de la ficha de un medio.
class AdminMediaFormView extends StatefulWidget {
  const AdminMediaFormView({
    super.key,
    required this.onBack,
    required this.onOpenManage,
    this.mediaId,
  });

  final int? mediaId;
  final VoidCallback onBack;
  final ValueChanged<int> onOpenManage;

  @override
  State<AdminMediaFormView> createState() => _AdminMediaFormViewState();
}

class _AdminMediaFormViewState extends State<AdminMediaFormView> {
  final _title = TextEditingController();
  final _originalTitle = TextEditingController();
  final _slug = TextEditingController();
  final _synopsis = TextEditingController();
  final _releaseYear = TextEditingController();
  final _endYear = TextEditingController();
  final _durationMinutes = TextEditingController();
  final _episodeDurationMinutes = TextEditingController();
  final _studio = TextEditingController();
  final _country = TextEditingController();
  final _trailerUrl = TextEditingController();

  String _category = 'ANIME';
  String _format = 'SERIES';
  String _status = 'FINISHED';
  String _demographic = '';
  int _minAge = 0;
  bool _featured = false;
  final Set<int> _selectedGenres = {};

  List<AdminGenre> _genres = const [];
  bool _loaded = false;
  bool _loading = true;
  bool _saving = false;
  bool _deleting = false;
  String? _loadError;
  String? _message;
  String? _error;

  bool get _isEdit => widget.mediaId != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      _load();
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _originalTitle.dispose();
    _slug.dispose();
    _synopsis.dispose();
    _releaseYear.dispose();
    _endYear.dispose();
    _durationMinutes.dispose();
    _episodeDurationMinutes.dispose();
    _studio.dispose();
    _country.dispose();
    _trailerUrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final repo = context.read<AdminRepository>();
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final results = await Future.wait<Object?>([
        repo.genres(),
        if (widget.mediaId != null)
          repo.mediaDetail(widget.mediaId!)
        else
          Future<AdminMediaDetail?>.value(),
      ]);
      if (!mounted) {
        return;
      }
      final genres = results[0] as List<AdminGenre>;
      final media = results[1] as AdminMediaDetail?;
      setState(() {
        _genres = genres;
        if (media != null) {
          _category = media.category;
          _format = media.format;
          _status = media.status;
          _demographic = media.demographic ?? '';
          _minAge = media.minAge ?? 0;
          _featured = media.featured;
          _title.text = media.title;
          _originalTitle.text = media.originalTitle ?? '';
          _slug.text = media.slug;
          _synopsis.text = media.synopsis ?? '';
          _releaseYear.text = media.releaseYear?.toString() ?? '';
          _endYear.text = media.endYear?.toString() ?? '';
          _durationMinutes.text = media.durationMinutes?.toString() ?? '';
          _episodeDurationMinutes.text =
              media.episodeDurationMinutes?.toString() ?? '';
          _studio.text = media.studio ?? '';
          _country.text = media.country ?? '';
          _trailerUrl.text = media.trailerUrl ?? '';
          _selectedGenres
            ..clear()
            ..addAll(media.genres.map((genre) => genre.id));
        }
        _loading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _loadError = messageFromError(error);
      });
    }
  }

  List<DropdownMenuItem<String>> _items(
    String current,
    List<({String value, String label})> options,
  ) {
    final list = [...options];
    if (!list.any((item) => item.value == current)) {
      list.add((
        value: current,
        label: current.isEmpty ? 'Sin definir' : current,
      ));
    }
    return [
      for (final item in list)
        DropdownMenuItem(
          value: item.value,
          child: Text(item.label, overflow: TextOverflow.ellipsis),
        ),
    ];
  }

  Future<void> _save() async {
    if (_saving) {
      return;
    }
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() {
        _message = null;
        _error = 'El título es obligatorio.';
      });
      return;
    }
    setState(() {
      _saving = true;
      _message = null;
      _error = null;
    });
    final repo = context.read<AdminRepository>();
    final body = <String, dynamic>{
      'category': _category,
      'format': _format,
      'title': title,
      'status': _status,
      'featured': _featured,
      'minAge': _minAge,
      'genreIds': _selectedGenres.toList(),
      if (cleanAdminText(_originalTitle.text) != null)
        'originalTitle': cleanAdminText(_originalTitle.text),
      if (cleanAdminText(_slug.text) != null)
        'slug': cleanAdminText(_slug.text),
      if (cleanAdminText(_synopsis.text) != null)
        'synopsis': cleanAdminText(_synopsis.text),
      if (parseIntOrNull(_releaseYear.text) != null)
        'releaseYear': parseIntOrNull(_releaseYear.text),
      if (parseIntOrNull(_endYear.text) != null)
        'endYear': parseIntOrNull(_endYear.text),
      if (_demographic.isNotEmpty) 'demographic': _demographic,
      if (parseIntOrNull(_durationMinutes.text) != null)
        'durationMinutes': parseIntOrNull(_durationMinutes.text),
      if (parseIntOrNull(_episodeDurationMinutes.text) != null)
        'episodeDurationMinutes': parseIntOrNull(_episodeDurationMinutes.text),
      if (cleanAdminText(_country.text) != null)
        'country': cleanAdminText(_country.text),
      if (cleanAdminText(_studio.text) != null)
        'studio': cleanAdminText(_studio.text),
      if (cleanAdminText(_trailerUrl.text) != null)
        'trailerUrl': cleanAdminText(_trailerUrl.text),
    };
    try {
      if (widget.mediaId == null) {
        final created = await repo.createMedia(body);
        if (!mounted) {
          return;
        }
        setState(() => _saving = false);
        widget.onOpenManage(created.id);
        return;
      }
      final updated = await repo.updateMedia(widget.mediaId!, body);
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _slug.text = updated.slug;
        _message = 'Los datos del medio se han guardado.';
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _error = messageFromError(error);
      });
    }
  }

  Future<void> _delete() async {
    final id = widget.mediaId;
    if (id == null || _deleting) {
      return;
    }
    final confirmed = await showAdminConfirm(
      context,
      title: 'Eliminar medio',
      message: '¿Eliminar este medio y todo su contenido asociado?',
    );
    if (!confirmed || !mounted) {
      return;
    }
    setState(() {
      _deleting = true;
      _message = null;
      _error = null;
    });
    try {
      await context.read<AdminRepository>().deleteMedia(id);
      if (!mounted) {
        return;
      }
      widget.onBack();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _deleting = false;
        _error = messageFromError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminSectionHeader(
          title: _isEdit ? 'Editar medio' : 'Nuevo medio',
          description: _isEdit
              ? 'Actualiza los metadatos del título. Los vídeos y temporadas se gestionan aparte.'
              : 'Crea la ficha del título. Después podrás añadir temporadas, vídeos e imágenes.',
          actions: [
            AdminButton(
              label: 'Volver a medios',
              icon: Icons.arrow_back,
              secondary: true,
              onPressed: widget.onBack,
            ),
          ],
        ),
        if (_loading)
          const AdminLoading(message: 'Cargando datos del medio...'),
        if (_loadError != null && !_loading)
          AdminCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No se pudo cargar el medio.',
                  style: TextStyle(color: palette.textPrimary),
                ),
                const SizedBox(height: 6),
                Text(
                  _loadError!,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 12),
                AdminButton(
                  label: 'Reintentar',
                  icon: Icons.refresh,
                  secondary: true,
                  small: true,
                  onPressed: _load,
                ),
              ],
            ),
          ),
        if (!_loading && _loadError == null) ...[
          if (_message != null) AdminBanner(message: _message!, isError: false),
          if (_error != null) AdminBanner(message: _error!),
          AdminCard(
            title: 'Identidad',
            subtitle: 'Título, formato y sinopsis que verá el público.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AdminFormGrid(
                  children: [
                    AdminField(
                      label: 'Título *',
                      child: AdminInput(
                        controller: _title,
                        icon: Icons.title,
                        onSubmitted: (_) => _save(),
                      ),
                    ),
                    AdminField(
                      label: 'Título original',
                      child: AdminInput(controller: _originalTitle),
                    ),
                    AdminField(
                      label: 'Slug (URL)',
                      child: AdminInput(
                        controller: _slug,
                        hint: 'se genera a partir del título',
                        icon: Icons.link_outlined,
                      ),
                    ),
                    AdminField(
                      label: 'Categoría',
                      child: AdminDropdown<String>(
                        value: _category,
                        items: _items(_category, const [
                          (value: 'ANIME', label: 'Anime'),
                          (value: 'CARTOON', label: 'Caricatura'),
                          (value: 'LIVE_ACTION', label: 'Acción real'),
                          (value: 'OTHER', label: 'Otros'),
                        ]),
                        onChanged: (value) => setState(() => _category = value),
                      ),
                    ),
                    AdminField(
                      label: 'Formato',
                      child: AdminDropdown<String>(
                        value: _format,
                        items: _items(_format, const [
                          (value: 'SERIES', label: 'Serie'),
                          (value: 'MOVIE', label: 'Película'),
                          (value: 'OVA', label: 'OVA'),
                          (value: 'ONA', label: 'ONA'),
                          (value: 'SPECIAL', label: 'Especial'),
                          (value: 'SHORT', label: 'Corto'),
                        ]),
                        onChanged: (value) => setState(() => _format = value),
                      ),
                    ),
                    AdminField(
                      label: 'Estado',
                      child: AdminDropdown<String>(
                        value: _status,
                        items: _items(_status, const [
                          (value: 'ONGOING', label: 'En emisión'),
                          (value: 'FINISHED', label: 'Finalizado'),
                          (value: 'UPCOMING', label: 'Próximamente'),
                          (value: 'CANCELLED', label: 'Cancelado'),
                        ]),
                        onChanged: (value) => setState(() => _status = value),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                AdminField(
                  label: 'Sinopsis',
                  child: AdminInput(
                    controller: _synopsis,
                    hint: 'Argumento del título…',
                    maxLines: 4,
                  ),
                ),
              ],
            ),
          ),
          AdminCard(
            title: 'Clasificación',
            subtitle: 'Años, edad recomendada y demografía.',
            child: AdminFormGrid(
              children: [
                AdminField(
                  label: 'Año de estreno',
                  child: AdminInput(
                    controller: _releaseYear,
                    keyboardType: TextInputType.number,
                    icon: Icons.calendar_today_outlined,
                  ),
                ),
                AdminField(
                  label: 'Año de fin',
                  child: AdminInput(
                    controller: _endYear,
                    keyboardType: TextInputType.number,
                    icon: Icons.event_busy_outlined,
                  ),
                ),
                AdminField(
                  label: 'Edad mínima',
                  child: AdminDropdown<int>(
                    value: _minAge,
                    items: [
                      for (final age in {
                        0,
                        7,
                        13,
                        16,
                        18,
                        if (!const [0, 7, 13, 16, 18].contains(_minAge))
                          _minAge,
                      })
                        DropdownMenuItem(value: age, child: Text('+$age')),
                    ],
                    onChanged: (value) => setState(() => _minAge = value),
                  ),
                ),
                AdminField(
                  label: 'Demografía',
                  child: AdminDropdown<String>(
                    value: _demographic,
                    items: _items(_demographic, const [
                      (value: '', label: 'Sin definir'),
                      (value: 'SHOUNEN', label: 'Shounen'),
                      (value: 'SEINEN', label: 'Seinen'),
                      (value: 'SHOJO', label: 'Shojo'),
                      (value: 'JOSEI', label: 'Josei'),
                      (value: 'KODOMO', label: 'Kodomo'),
                      (value: 'NONE', label: 'Ninguna'),
                    ]),
                    onChanged: (value) => setState(() => _demographic = value),
                  ),
                ),
                AdminField(
                  label: 'Duración de película (min)',
                  child: AdminInput(
                    controller: _durationMinutes,
                    keyboardType: TextInputType.number,
                    icon: Icons.timer_outlined,
                  ),
                ),
                AdminField(
                  label: 'Duración por episodio (min)',
                  child: AdminInput(
                    controller: _episodeDurationMinutes,
                    keyboardType: TextInputType.number,
                    icon: Icons.timer_outlined,
                  ),
                ),
              ],
            ),
          ),
          AdminCard(
            title: 'Producción y publicación',
            subtitle: 'Estudio, país y tráiler externo.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AdminFormGrid(
                  children: [
                    AdminField(
                      label: 'Estudio',
                      child: AdminInput(
                        controller: _studio,
                        icon: Icons.business_outlined,
                      ),
                    ),
                    AdminField(
                      label: 'País',
                      child: AdminInput(
                        controller: _country,
                        icon: Icons.public_outlined,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                AdminField(
                  label: 'URL del tráiler',
                  child: AdminInput(
                    controller: _trailerUrl,
                    hint: 'https://...',
                    icon: Icons.movie_filter_outlined,
                    urlMode: true,
                  ),
                ),
                const SizedBox(height: 8),
                AdminCheckbox(
                  value: _featured,
                  onChanged: (value) => setState(() => _featured = value),
                  label: 'Destacar en la portada',
                ),
              ],
            ),
          ),
          AdminCard(
            title: 'Géneros',
            subtitle: 'Selecciona todos los que correspondan.',
            child: _genres.isEmpty
                ? Text(
                    'No hay géneros todavía. Crea uno en la sección Géneros.',
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 13,
                    ),
                  )
                : Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      for (final genre in _genres)
                        AdminCheckbox(
                          value: _selectedGenres.contains(genre.id),
                          onChanged: (checked) {
                            setState(() {
                              if (checked) {
                                _selectedGenres.add(genre.id);
                              } else {
                                _selectedGenres.remove(genre.id);
                              }
                            });
                          },
                          label: genre.name,
                        ),
                    ],
                  ),
          ),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              AdminButton(
                label: _saving
                    ? 'Guardando…'
                    : _isEdit
                    ? 'Guardar cambios'
                    : 'Crear medio',
                icon: Icons.save_outlined,
                busy: _saving,
                onPressed: _save,
              ),
              if (_isEdit) ...[
                AdminButton(
                  label: 'Gestionar contenido',
                  icon: Icons.tune,
                  secondary: true,
                  onPressed: () => widget.onOpenManage(widget.mediaId!),
                ),
                AdminButton(
                  label: _deleting ? 'Eliminando…' : 'Eliminar medio',
                  icon: Icons.delete_outline,
                  danger: true,
                  busy: _deleting,
                  onPressed: _delete,
                ),
              ],
            ],
          ),
          const SizedBox(height: 24),
        ],
      ],
    );
  }
}
