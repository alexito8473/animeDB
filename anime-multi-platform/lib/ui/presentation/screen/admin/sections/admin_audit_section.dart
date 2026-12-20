import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/core/utils/error_messages.dart';
import 'package:anime_multi_platform/ui/data/models/admin/admin_models.dart';
import 'package:anime_multi_platform/ui/data/repositories/admin/admin_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../widgets/admin_widgets.dart';

/// Consulta paginada del registro de auditoría.
class AdminAuditSection extends StatefulWidget {
  const AdminAuditSection({super.key});

  @override
  State<AdminAuditSection> createState() => _AdminAuditSectionState();
}

class _AdminAuditSectionState extends State<AdminAuditSection> {
  final _search = TextEditingController();
  final _fromDate = TextEditingController();
  final _toDate = TextEditingController();
  String _action = '';

  List<AdminAuditLog> _logs = const [];
  int _page = 0;
  int _totalPages = 0;
  int _totalElements = 0;
  bool _loaded = false;
  bool _loading = true;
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
    _fromDate.dispose();
    _toDate.dispose();
    super.dispose();
  }

  DateTime? _parseStart(String raw) {
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed == null) {
      return null;
    }
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  DateTime? _parseEnd(String raw) {
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed == null) {
      return null;
    }
    return DateTime(parsed.year, parsed.month, parsed.day, 23, 59, 59);
  }

  Future<void> _load() async {
    final repo = context.read<AdminRepository>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await repo.audit(
        search: _search.text,
        action: _action.isEmpty ? null : _action,
        from: _parseStart(_fromDate.text),
        to: _parseEnd(_toDate.text),
        page: _page,
        size: 30,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _logs = page.content;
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
        _error = messageFromError(error);
      });
    }
  }

  void _applyFilters() {
    _page = 0;
    _load();
  }

  void _clearFilters() {
    setState(() {
      _search.clear();
      _fromDate.clear();
      _toDate.clear();
      _action = '';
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

  Future<void> _showDetails(AdminAuditLog log) async {
    final palette = context.palette;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette.surface,
        title: Text(
          'Detalles · ${adminAuditActionLabel(log.action)}',
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.surfaceElevated,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: palette.border),
              ),
              child: SelectableText(
                log.details,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 12.5,
                  fontFamily: 'monospace',
                  height: 1.45,
                ),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  bool _isDangerAction(String action) =>
      action.contains('FAILED') ||
      action.contains('LOCKED') ||
      action.contains('REJECTED') ||
      action.contains('RATE_LIMITED');

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AdminSectionHeader(
          title: 'Auditoría',
          description: 'Registro de accesos, cambios de contraseña, gestión de administradores y límites alcanzados. Nunca se guardan contraseñas ni tokens en claro.',
        ),
        if (_error != null) AdminBanner(message: _error!),
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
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
                        hint: 'Actor, objetivo, IP o detalle…',
                        icon: Icons.search,
                        onSubmitted: (_) => _applyFilters(),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 240,
                    child: AdminField(
                      label: 'Acción',
                      child: AdminDropdown<String>(
                        value: _action,
                        items: [
                          const DropdownMenuItem(
                            value: '',
                            child: Text('Todas las acciones'),
                          ),
                          for (final action in adminAuditActions)
                            DropdownMenuItem(
                              value: action,
                              child: Text(
                                adminAuditActionLabel(action),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (value) => setState(() => _action = value),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 150,
                    child: AdminField(
                      label: 'Desde',
                      child: AdminInput(
                        controller: _fromDate,
                        hint: 'AAAA-MM-DD',
                        icon: Icons.event_outlined,
                        onSubmitted: (_) => _applyFilters(),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 150,
                    child: AdminField(
                      label: 'Hasta',
                      child: AdminInput(
                        controller: _toDate,
                        hint: 'AAAA-MM-DD',
                        icon: Icons.event_outlined,
                        onSubmitted: (_) => _applyFilters(),
                      ),
                    ),
                  ),
                  AdminButton(
                    label: 'Filtrar',
                    icon: Icons.filter_alt_outlined,
                    small: true,
                    onPressed: _applyFilters,
                  ),
                  AdminLinkButton(
                    label: 'Limpiar',
                    muted: true,
                    onPressed: _clearFilters,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildContent(palette),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildContent(AppPalette palette) {
    if (_loading) {
      return const AdminLoading(message: 'Cargando auditoría...');
    }
    if (_logs.isEmpty) {
      return const AdminEmptyState(
        icon: Icons.history,
        title: 'Sin registros',
        message: 'No hay registros que coincidan con los filtros.',
      );
    }
    final dangerColor = const Color(0xFFFF6B63);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminDataTable(
          minWidth: 980,
          columns: const [
            AdminTableColumn('Fecha', width: 138),
            AdminTableColumn('Actor', flex: 2),
            AdminTableColumn('Acción', flex: 2),
            AdminTableColumn('Objetivo', flex: 2),
            AdminTableColumn('IP', width: 120),
            AdminTableColumn('Detalles', width: 90),
          ],
          rows: [
            for (final log in _logs)
              [
                Text(
                  formatAdminDateTime(log.createdAt),
                  style: TextStyle(color: palette.textSecondary, fontSize: 12),
                ),
                Text(
                  log.actorUsername.trim().isEmpty
                      ? 'sistema'
                      : log.actorUsername,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: AdminBadge(
                    text: adminAuditActionLabel(log.action),
                    color: _isDangerAction(log.action)
                        ? dangerColor
                        : palette.accent,
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      log.targetType.trim().isEmpty ? '—' : log.targetType,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 12.5,
                      ),
                    ),
                    if (log.targetId.trim().isNotEmpty)
                      Text(
                        '#${log.targetId}',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                  ],
                ),
                Text(
                  log.ipAddress.trim().isEmpty ? '—' : log.ipAddress,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: palette.textSecondary, fontSize: 12),
                ),
                log.details.trim().isEmpty
                    ? Text('—', style: TextStyle(color: palette.textSecondary))
                    : Align(
                        alignment: Alignment.centerLeft,
                        child: AdminLinkButton(
                          label: 'Ver',
                          onPressed: () => _showDetails(log),
                        ),
                      ),
              ],
          ],
        ),
        AdminPagination(
          page: _page,
          totalPages: _totalPages,
          totalElements: _totalElements,
          itemLabel: 'registro(s)',
          onPage: _changePage,
        ),
      ],
    );
  }
}
