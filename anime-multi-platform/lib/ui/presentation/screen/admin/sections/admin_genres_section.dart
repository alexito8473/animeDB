import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/core/utils/error_messages.dart';
import 'package:anime_multi_platform/ui/data/models/admin/admin_models.dart';
import 'package:anime_multi_platform/ui/data/repositories/admin/admin_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../widgets/admin_widgets.dart';

/// Gestión completa de géneros (listar, crear, editar y eliminar).
class AdminGenresSection extends StatefulWidget {
  const AdminGenresSection({super.key});

  @override
  State<AdminGenresSection> createState() => _AdminGenresSectionState();
}

class _AdminGenresSectionState extends State<AdminGenresSection> {
  final _name = TextEditingController();
  final _slug = TextEditingController();
  final _description = TextEditingController();

  List<AdminGenre> _genres = const [];
  int? _editingId;
  bool _loaded = false;
  bool _loading = true;
  bool _loadError = false;
  bool _saving = false;
  String? _message;
  String? _error;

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
    _name.dispose();
    _slug.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final repo = context.read<AdminRepository>();
    setState(() {
      _loading = true;
      _loadError = false;
    });
    try {
      final genres = await repo.genres();
      if (!mounted) {
        return;
      }
      setState(() {
        _genres = genres;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loadError = true;
        _loading = false;
      });
    }
  }

  void _edit(AdminGenre genre) {
    setState(() {
      _editingId = genre.id;
      _name.text = genre.name;
      _slug.text = genre.slug;
      _description.text = genre.description ?? '';
      _message = null;
      _error = null;
    });
  }

  void _reset() {
    setState(() {
      _editingId = null;
      _name.clear();
      _slug.clear();
      _description.clear();
    });
  }

  Future<void> _save() async {
    if (_saving) {
      return;
    }
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() {
        _message = null;
        _error = 'El nombre del género es obligatorio.';
      });
      return;
    }
    setState(() {
      _saving = true;
      _message = null;
      _error = null;
    });
    final repo = context.read<AdminRepository>();
    final slug = cleanAdminText(_slug.text);
    final description = _description.text.trim();
    try {
      if (_editingId != null) {
        await repo.updateGenre(
          _editingId!,
          name: name,
          slug: slug,
          description: description,
        );
      } else {
        await repo.createGenre(
          name: name,
          slug: slug,
          description: description,
        );
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _message = 'Género guardado correctamente.';
        _editingId = null;
        _name.clear();
        _slug.clear();
        _description.clear();
      });
      await _load();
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

  Future<void> _delete(AdminGenre genre) async {
    final confirmed = await showAdminConfirm(
      context,
      title: 'Eliminar género',
      message: '¿Eliminar el género «${genre.name}»?',
    );
    if (!confirmed || !mounted) {
      return;
    }
    setState(() {
      _message = null;
      _error = null;
    });
    try {
      await context.read<AdminRepository>().deleteGenre(genre.id);
      if (!mounted) {
        return;
      }
      setState(() {
        _message = 'Género eliminado.';
        if (_editingId == genre.id) {
          _editingId = null;
          _name.clear();
          _slug.clear();
          _description.clear();
        }
      });
      await _load();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _error = messageFromError(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AdminSectionHeader(
          title: 'Géneros',
          description: 'Categorías que se asignan a los títulos del catálogo.',
        ),
        if (_message != null) AdminBanner(message: _message!, isError: false),
        if (_error != null) AdminBanner(message: _error!),
        AdminCard(
          title: _editingId != null ? 'Editar género' : 'Nuevo género',
          subtitle: 'El slug se genera automáticamente si se deja vacío.',
          trailing: _editingId != null
              ? AdminLinkButton(label: 'Cancelar edición', onPressed: _reset)
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AdminFormGrid(
                children: [
                  AdminField(
                    label: 'Nombre *',
                    child: AdminInput(
                      controller: _name,
                      hint: 'Acción, Aventura, Comedia...',
                      icon: Icons.sell_outlined,
                    ),
                  ),
                  AdminField(
                    label: 'Slug',
                    child: AdminInput(
                      controller: _slug,
                      hint: 'se genera automáticamente',
                      icon: Icons.link_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              AdminField(
                label: 'Descripción',
                child: AdminInput(
                  controller: _description,
                  hint: 'Descripción breve del género',
                  icon: Icons.notes_outlined,
                  maxLines: 2,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  AdminButton(
                    label: _editingId != null
                        ? 'Guardar género'
                        : 'Crear género',
                    icon: Icons.save_outlined,
                    busy: _saving,
                    onPressed: _save,
                  ),
                  if (_editingId != null)
                    AdminButton(
                      label: 'Descartar cambios',
                      secondary: true,
                      onPressed: _reset,
                    ),
                ],
              ),
            ],
          ),
        ),
        AdminCard(
          title: 'Géneros registrados',
          subtitle: '${_genres.length} en el catálogo.',
          trailing: AdminButton(
            label: 'Actualizar',
            icon: Icons.refresh,
            secondary: true,
            small: true,
            onPressed: _loading ? null : _load,
          ),
          child: _buildList(palette),
        ),
      ],
    );
  }

  Widget _buildList(AppPalette palette) {
    if (_loading) {
      return const AdminLoading(message: 'Cargando géneros...');
    }
    if (_loadError) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'No se pudieron cargar los géneros.',
            style: TextStyle(color: palette.textSecondary),
          ),
          const SizedBox(height: 10),
          AdminButton(
            label: 'Reintentar',
            secondary: true,
            small: true,
            onPressed: _load,
          ),
        ],
      );
    }
    if (_genres.isEmpty) {
      return const AdminEmptyState(
        icon: Icons.sell_outlined,
        title: 'No hay géneros',
        message: 'Crea el primero con el formulario de arriba.',
      );
    }
    return AdminDataTable(
      minWidth: 720,
      columns: const [
        AdminTableColumn('Nombre', flex: 2),
        AdminTableColumn('Slug', flex: 2),
        AdminTableColumn('Descripción', flex: 3),
        AdminTableColumn('', width: 150),
      ],
      rows: [
        for (final genre in _genres)
          [
            Text(
              genre.name,
              style: TextStyle(
                color: palette.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              genre.slug,
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 12.5,
                fontFamily: 'monospace',
              ),
            ),
            Text(
              genre.description?.trim().isNotEmpty == true
                  ? genre.description!
                  : '—',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
            ),
            Wrap(
              spacing: 2,
              children: [
                AdminLinkButton(label: 'Editar', onPressed: () => _edit(genre)),
                AdminLinkButton(
                  label: 'Eliminar',
                  danger: true,
                  onPressed: () => _delete(genre),
                ),
              ],
            ),
          ],
      ],
    );
  }
}
