import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/core/config/app_config.dart';
import 'package:anime_multi_platform/core/utils/error_messages.dart';
import 'package:anime_multi_platform/ui/data/models/admin/admin_models.dart';
import 'package:anime_multi_platform/ui/data/repositories/admin/admin_repository.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../widgets/admin_widgets.dart';

/// Listado paginado de medios con búsqueda y filtros.
class AdminMediaListView extends StatefulWidget {
  const AdminMediaListView({
    super.key,
    required this.onNew,
    required this.onEdit,
    required this.onManage,
  });

  final VoidCallback onNew;
  final ValueChanged<int> onEdit;
  final ValueChanged<int> onManage;

  @override
  State<AdminMediaListView> createState() => _AdminMediaListViewState();
}

class _AdminMediaListViewState extends State<AdminMediaListView> {
  final _search = TextEditingController();
  String _category = '';
  String _format = '';
  String _status = '';
  int _page = 0;
  int _totalPages = 0;
  int _totalElements = 0;
  List<AdminMediaSummary> _media = const [];
  bool _loaded = false;
  bool _loading = true;
  bool _failed = false;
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
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final repo = context.read<AdminRepository>();
    setState(() {
      _loading = true;
      _failed = false;
      _error = null;
    });
    try {
      final page = await repo.mediaPage(
        query: _search.text,
        category: _category,
        format: _format,
        status: _status,
        page: _page,
        size: 20,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _media = page.content;
        _page = page.page;
        _totalPages = page.totalPages;
        _totalElements = page.totalElements;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _failed = true;
        _error = messageFromError(error);
      });
    }
  }

  void _applyFilters() {
    _page = 0;
    _load();
  }

  void _resetFilters() {
    setState(() {
      _search.clear();
      _category = '';
      _format = '';
      _status = '';
    });
    _applyFilters();
  }

  void _changePage(int page) {
    if (page < 0 || page >= _totalPages) {
      return;
    }
    setState(() => _page = page);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminSectionHeader(
          title: 'Medios',
          description: '$_totalElements títulos en el catálogo.',
          actions: [
            AdminButton(
              label: 'Añadir medio',
              icon: Icons.add,
              onPressed: widget.onNew,
            ),
          ],
        ),
        AdminCard(
          padding: const EdgeInsets.all(14),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              SizedBox(
                width: 260,
                child: AdminField(
                  label: 'Buscar',
                  child: AdminInput(
                    controller: _search,
                    hint: 'Título o sinopsis…',
                    icon: Icons.search,
                    onSubmitted: (_) => _applyFilters(),
                  ),
                ),
              ),
              SizedBox(
                width: 170,
                child: AdminField(
                  label: 'Categoría',
                  child: AdminDropdown<String>(
                    value: _category,
                    items: const [
                      DropdownMenuItem(value: '', child: Text('Todas')),
                      DropdownMenuItem(value: 'ANIME', child: Text('Anime')),
                      DropdownMenuItem(
                        value: 'CARTOON',
                        child: Text('Caricaturas'),
                      ),
                      DropdownMenuItem(
                        value: 'LIVE_ACTION',
                        child: Text('Acción real'),
                      ),
                      DropdownMenuItem(value: 'OTHER', child: Text('Otros')),
                    ],
                    onChanged: (value) => setState(() => _category = value),
                  ),
                ),
              ),
              SizedBox(
                width: 160,
                child: AdminField(
                  label: 'Formato',
                  child: AdminDropdown<String>(
                    value: _format,
                    items: const [
                      DropdownMenuItem(value: '', child: Text('Todos')),
                      DropdownMenuItem(value: 'SERIES', child: Text('Series')),
                      DropdownMenuItem(
                        value: 'MOVIE',
                        child: Text('Películas'),
                      ),
                      DropdownMenuItem(value: 'OVA', child: Text('OVAs')),
                      DropdownMenuItem(value: 'ONA', child: Text('ONAs')),
                      DropdownMenuItem(
                        value: 'SPECIAL',
                        child: Text('Especiales'),
                      ),
                      DropdownMenuItem(value: 'SHORT', child: Text('Cortos')),
                    ],
                    onChanged: (value) => setState(() => _format = value),
                  ),
                ),
              ),
              SizedBox(
                width: 170,
                child: AdminField(
                  label: 'Estado',
                  child: AdminDropdown<String>(
                    value: _status,
                    items: const [
                      DropdownMenuItem(value: '', child: Text('Todos')),
                      DropdownMenuItem(
                        value: 'ONGOING',
                        child: Text('En emisión'),
                      ),
                      DropdownMenuItem(
                        value: 'FINISHED',
                        child: Text('Finalizado'),
                      ),
                      DropdownMenuItem(
                        value: 'UPCOMING',
                        child: Text('Próximamente'),
                      ),
                      DropdownMenuItem(
                        value: 'CANCELLED',
                        child: Text('Cancelado'),
                      ),
                    ],
                    onChanged: (value) => setState(() => _status = value),
                  ),
                ),
              ),
              AdminButton(
                label: 'Filtrar',
                icon: Icons.filter_alt_outlined,
                small: true,
                onPressed: _applyFilters,
              ),
              AdminButton(
                label: 'Limpiar',
                secondary: true,
                small: true,
                onPressed: _resetFilters,
              ),
            ],
          ),
        ),
        AdminCard(
          padding: const EdgeInsets.all(14),
          child: _buildContent(palette),
        ),
      ],
    );
  }

  Widget _buildContent(AppPalette palette) {
    if (_loading) {
      return const AdminLoading(message: 'Cargando medios...');
    }
    if (_failed) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _error ?? 'No se pudieron cargar los medios.',
            style: TextStyle(color: palette.textSecondary),
          ),
          const SizedBox(height: 10),
          AdminButton(
            label: 'Reintentar',
            icon: Icons.refresh,
            secondary: true,
            small: true,
            onPressed: _load,
          ),
        ],
      );
    }
    if (_media.isEmpty) {
      return AdminEmptyState(
        icon: Icons.movie_outlined,
        title: 'No hay medios con esos filtros',
        message: 'Cambia la búsqueda o crea un título nuevo.',
        action: AdminButton(
          label: 'Añadir medio',
          icon: Icons.add,
          onPressed: widget.onNew,
        ),
      );
    }
    final config = context.read<AppConfig>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminDataTable(
          minWidth: 860,
          columns: const [
            AdminTableColumn('', width: 58),
            AdminTableColumn('Título', flex: 3),
            AdminTableColumn('Tipo', flex: 2),
            AdminTableColumn('Año', width: 66),
            AdminTableColumn('Estado', width: 110),
            AdminTableColumn('Destacado', width: 88),
            AdminTableColumn('', width: 210),
          ],
          rows: [
            for (final item in _media)
              [
                AdminThumb(
                  url: config.resolveUrl(item.posterUrl),
                  width: 40,
                  height: 56,
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      item.slug,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 11.5,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 5,
                  runSpacing: 4,
                  children: [
                    AdminBadge(
                      text: adminMediaFormatLabel(item.format.apiValue),
                    ),
                    AdminBadge(
                      text: adminMediaCategoryLabel(item.category.apiValue),
                      color: palette.textSecondary,
                      outlined: true,
                    ),
                  ],
                ),
                Text(
                  item.releaseYear?.toString() ?? '—',
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
                Text(
                  item.status.label,
                  style: TextStyle(color: palette.textPrimary, fontSize: 12.5),
                ),
                Text(
                  item.featured ? 'Sí' : 'No',
                  style: TextStyle(
                    color: item.featured
                        ? palette.accent
                        : palette.textSecondary,
                    fontSize: 12.5,
                    fontWeight: item.featured
                        ? FontWeight.w700
                        : FontWeight.w400,
                  ),
                ),
                Wrap(
                  spacing: 2,
                  children: [
                    AdminLinkButton(
                      label: 'Editar',
                      onPressed: () => widget.onEdit(item.id),
                    ),
                    AdminLinkButton(
                      label: 'Gestionar',
                      onPressed: () => widget.onManage(item.id),
                    ),
                    AdminLinkButton(
                      label: 'Ver',
                      muted: true,
                      onPressed: () => context.push(
                        '/media/${Uri.encodeComponent(item.slug)}',
                      ),
                    ),
                  ],
                ),
              ],
          ],
        ),
        AdminPagination(
          page: _page,
          totalPages: _totalPages,
          totalElements: _totalElements,
          itemLabel: 'título(s)',
          onPage: _changePage,
        ),
      ],
    );
  }
}
