import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/ui/data/repositories/admin/admin_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../widgets/admin_widgets.dart';

typedef AdminNavigateCallback = void Function(String section);

/// Resumen inicial del panel con contadores y accesos rápidos.
class AdminOverviewSection extends StatefulWidget {
  const AdminOverviewSection({
    super.key,
    required this.onOpenSection,
    required this.onNewMedia,
    required this.canReadContent,
    required this.canReadStorage,
    this.canManageAccounts = false,
    required this.canManageAdmins,
    required this.canReadAudit,
  });

  final ValueChanged<String> onOpenSection;
  final VoidCallback onNewMedia;
  final bool canReadContent;
  final bool canReadStorage;
  final bool canManageAccounts;
  final bool canManageAdmins;
  final bool canReadAudit;

  @override
  State<AdminOverviewSection> createState() => _AdminOverviewSectionState();
}

class _AdminOverviewSectionState extends State<AdminOverviewSection> {
  bool _loaded = false;
  bool _loading = true;
  int? _mediaCount;
  int? _genreCount;
  int? _rootFileCount;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      _load();
    }
  }

  Future<void> _load() async {
    final repo = context.read<AdminRepository>();
    setState(() => _loading = true);

    Future<int?> count(Future<int> Function() action) async {
      try {
        return await action();
      } catch (_) {
        return null;
      }
    }

    final results = await Future.wait<int?>([
      if (widget.canReadContent)
        count(() async => (await repo.mediaPage(size: 1)).totalElements)
      else
        Future<int?>.value(),
      if (widget.canReadContent)
        count(() async => (await repo.genres()).length)
      else
        Future<int?>.value(),
      if (widget.canReadStorage)
        count(() async => (await repo.storageEntries()).length)
      else
        Future<int?>.value(),
    ]);

    if (!mounted) {
      return;
    }
    setState(() {
      _mediaCount = results[0];
      _genreCount = results[1];
      _rootFileCount = results[2];
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminSectionHeader(
          title: 'Resumen',
          description: 'Gestiona el catálogo, las temporadas, los vídeos y los archivos del servidor.',
          actions: [
            if (widget.canReadContent)
              AdminButton(
                label: 'Añadir medio',
                icon: Icons.add,
                onPressed: widget.onNewMedia,
              ),
          ],
        ),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            if (widget.canReadContent)
              _StatCard(
                icon: Icons.movie_outlined,
                value: _mediaCount,
                label: 'Medios en el catálogo',
                loading: _loading,
              ),
            if (widget.canReadContent)
              _StatCard(
                icon: Icons.category_outlined,
                value: _genreCount,
                label: 'Géneros registrados',
                loading: _loading,
              ),
            if (widget.canReadStorage)
              _StatCard(
                icon: Icons.folder_outlined,
                value: _rootFileCount,
                label: 'Elementos en la raíz de medios',
                loading: _loading,
              ),
          ],
        ),
        const SizedBox(height: 16),
        AdminCard(
          title: 'Accesos rápidos',
          subtitle: 'Las tareas más habituales del panel.',
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              if (widget.canReadContent) ...[
                _QuickCard(
                  icon: Icons.video_library_outlined,
                  title: 'Catálogo',
                  description: 'Busca, edita o elimina títulos existentes.',
                  onTap: () => widget.onOpenSection('media'),
                ),
                _QuickCard(
                  icon: Icons.add_box_outlined,
                  title: 'Nuevo medio',
                  description: 'Crea una película, serie, OVA o especial.',
                  onTap: widget.onNewMedia,
                ),
              ],
              if (widget.canReadStorage)
                _QuickCard(
                  icon: Icons.folder_open_outlined,
                  title: 'Archivos',
                  description: 'Sube películas, episodios y subtítulos.',
                  onTap: () => widget.onOpenSection('storage'),
                ),
              if (widget.canReadContent)
                _QuickCard(
                  icon: Icons.sell_outlined,
                  title: 'Géneros',
                  description: 'Administra las categorías del catálogo.',
                  onTap: () => widget.onOpenSection('genres'),
                ),
              if (widget.canManageAccounts)
                _QuickCard(
                  icon: Icons.people_outline,
                  title: 'Usuarios',
                  description: 'Gestiona cuentas, perfiles y contraseñas.',
                  onTap: () => widget.onOpenSection('accounts'),
                ),
              if (widget.canManageAdmins)
                _QuickCard(
                  icon: Icons.admin_panel_settings_outlined,
                  title: 'Administradores',
                  description: 'Crea, edita o desactiva cuentas de acceso.',
                  onTap: () => widget.onOpenSection('admins'),
                ),
              if (widget.canReadAudit)
                _QuickCard(
                  icon: Icons.history,
                  title: 'Auditoría',
                  description: 'Consulta los accesos y cambios registrados.',
                  onTap: () => widget.onOpenSection('audit'),
                ),
            ],
          ),
        ),
        AdminCard(
          title: 'Cómo subir un vídeo',
          subtitle: 'Dos formas equivalentes de dejar un archivo disponible para el reproductor.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Step(
                number: 1,
                title: 'Desde el panel',
                text: 'Entra en un medio, abre la sección de vídeos o de un episodio y usa «Subir archivo». El backend lo guarda en la carpeta correcta y crea la fuente automáticamente.',
              ),
              const SizedBox(height: 10),
              _Step(
                number: 2,
                title: 'Desde el gestor de archivos',
                text: 'Abre Archivos, crea las carpetas que necesites y sube los vídeos. Después registra la ruta local en el formulario de vídeo del medio o episodio.',
              ),
              const SizedBox(height: 10),
              _Step(
                number: 3,
                title: 'FileBrowser (opcional)',
                text: 'En Docker, el puerto 8081 permite gestionar la misma carpeta /srv/anime-platform/media con una interfaz de archivos.',
              ),
              const SizedBox(height: 14),
              AdminButton(
                label: 'Actualizar datos',
                icon: Icons.refresh,
                secondary: true,
                small: true,
                onPressed: _loading ? null : _load,
              ),
            ],
          ),
        ),
        Text(
          'Sesión de administración protegida con cookies HttpOnly y CSRF.',
          style: TextStyle(color: palette.textSecondary, fontSize: 11.5),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.loading,
  });

  final IconData icon;
  final int? value;
  final String label;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: 210,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: palette.accentSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: palette.accent, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  loading ? '…' : (value?.toString() ?? '—'),
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 11.5,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickCard extends StatelessWidget {
  const _QuickCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: palette.surfaceElevated,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        focusColor: palette.accentSoft,
        child: SizedBox(
          width: 230,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: palette.accent, size: 22),
                const SizedBox(height: 8),
                Text(
                  title,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12,
                    height: 1.35,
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

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.title, required this.text});

  final int number;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 12,
          backgroundColor: palette.accentSoft,
          child: Text(
            '$number',
            style: TextStyle(
              color: palette.accent,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 13,
                height: 1.45,
              ),
              children: [
                TextSpan(
                  text: '$title: ',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                TextSpan(text: text),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
