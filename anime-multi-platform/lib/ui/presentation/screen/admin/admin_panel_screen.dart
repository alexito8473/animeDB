import 'package:anime_multi_platform/app/admin/admin_controller.dart';
import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/widgets/app_focus_ring.dart';
import 'package:anime_multi_platform/ui/data/models/admin/admin_models.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'sections/admin_accounts_section.dart';
import 'sections/admin_admins_section.dart';
import 'sections/admin_audit_section.dart';
import 'sections/admin_genres_section.dart';
import 'sections/admin_media_section.dart';
import 'sections/admin_overview_section.dart';
import 'sections/admin_storage_section.dart';

/// Panel de administración con navegación por secciones y permisos.
class AdminPanelScreen extends StatefulWidget {
  const AdminPanelScreen({super.key, this.embedded = false});

  /// Se muestra dentro de la pestaña Administración del Home.
  final bool embedded;

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> {
  String _section = 'overview';
  bool _openNewMedia = false;
  bool _loggingOut = false;

  void _selectSection(String section, {bool newMedia = false}) {
    setState(() {
      _section = section;
      _openNewMedia = section == 'media' && newMedia;
    });
  }

  Future<void> _logout() async {
    if (_loggingOut) {
      return;
    }
    setState(() => _loggingOut = true);
    final controller = context.read<AdminController>();
    await controller.logout();
    if (!mounted) {
      return;
    }
    setState(() => _loggingOut = false);
    if (controller.isAuthenticated) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(controller.error ?? 'No se pudo cerrar la sesión.'),
        ),
      );
    }
  }

  void _goBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final controller = context.watch<AdminController>();
    final session = controller.session;
    if (session == null) {
      if (widget.embedded) {
        return const SizedBox.shrink();
      }
      return Scaffold(
        backgroundColor: palette.background,
        body: Center(child: CircularProgressIndicator(color: palette.accent)),
      );
    }

    final canReadContent = session.can('CONTENT_READ');
    final canReadStorage = session.can('STORAGE_READ');
    final canManageAccounts = session.can('ACCOUNT_MANAGE');
    final canManageAdmins = session.can('ADMIN_MANAGE');
    final canReadAudit = session.can('AUDIT_READ');

    final allowed = switch (_section) {
      'media' || 'genres' => canReadContent,
      'storage' => canReadStorage,
      'accounts' => canManageAccounts,
      'admins' => canManageAdmins,
      'audit' => canReadAudit,
      _ => true,
    };
    final activeSection = allowed ? _section : 'overview';

    final navItems = <_NavEntry>[
      const _NavEntry('overview', 'Resumen', Icons.dashboard_outlined),
      if (canReadContent) ...const [
        _NavEntry('media', 'Medios', Icons.video_library_outlined),
        _NavEntry('genres', 'Géneros', Icons.sell_outlined),
      ],
      if (canReadStorage)
        const _NavEntry('storage', 'Archivos', Icons.folder_outlined),
      if (canManageAccounts)
        const _NavEntry('accounts', 'Usuarios', Icons.people_outline),
      if (canManageAdmins)
        const _NavEntry(
          'admins',
          'Administradores',
          Icons.admin_panel_settings_outlined,
        ),
      if (canReadAudit) const _NavEntry('audit', 'Auditoría', Icons.history),
    ];

    Widget buildSidebar() {
      return _Sidebar(
        session: session,
        navItems: navItems,
        activeSection: activeSection,
        busy: _loggingOut,
        canOpenStorage:
            canReadStorage &&
            (session.roleCode == 'SUPER_ADMIN' ||
                session.roleCode == 'ADMIN_PRIMARY'),
        onSelect: (section) => _selectSection(section),
        onOpenStorage: () => _selectSection('storage'),
        onScanQr: () => context.push('/admin/qr-scan'),
        onChangePassword: () => context.push('/admin/change-password'),
        onGoHome: widget.embedded ? null : _goBack,
        onLogout: _loggingOut ? null : _logout,
      );
    }

    final content = _buildSection(
      activeSection,
      palette,
      canReadContent: canReadContent,
      canReadStorage: canReadStorage,
      canManageAccounts: canManageAccounts,
      canManageAdmins: canManageAdmins,
      canReadAudit: canReadAudit,
    );

    final width = MediaQuery.sizeOf(context).width;
    if (width >= 900) {
      final desktopBody = Row(
        children: [
          SizedBox(width: 252, child: buildSidebar()),
          VerticalDivider(width: 1, color: palette.border),
          Expanded(child: content),
        ],
      );
      if (widget.embedded) {
        return SafeArea(bottom: false, child: desktopBody);
      }
      return Scaffold(
        backgroundColor: palette.background,
        body: SafeArea(child: desktopBody),
      );
    }

    if (widget.embedded) {
      return SafeArea(
        bottom: false,
        child: Column(
          children: [
            Container(
              color: palette.surface,
              padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
              child: Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final item in navItems)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(item.label),
                                selected: activeSection == item.id,
                                onSelected: (_) => _selectSection(item.id),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Escanear QR',
                    icon: const Icon(Icons.qr_code_scanner),
                    onPressed: () => context.push('/admin/qr-scan'),
                  ),
                  IconButton(
                    tooltip: 'Cambiar contraseña',
                    icon: const Icon(Icons.password_outlined),
                    onPressed: () => context.push('/admin/change-password'),
                  ),
                  IconButton(
                    tooltip: 'Cerrar sesión',
                    icon: _loggingOut
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.logout),
                    onPressed: _loggingOut ? null : _logout,
                  ),
                ],
              ),
            ),
            Expanded(child: content),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.surface,
        foregroundColor: palette.textPrimary,
        title: const Text(
          'Panel de administración',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Escanear QR',
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () => context.push('/admin/qr-scan'),
          ),
          IconButton(
            tooltip: 'Cambiar contraseña',
            icon: const Icon(Icons.password_outlined),
            onPressed: () => context.push('/admin/change-password'),
          ),
          IconButton(
            tooltip: 'Cerrar sesión',
            icon: const Icon(Icons.logout),
            onPressed: _loggingOut ? null : _logout,
          ),
        ],
      ),
      drawer: Drawer(
        backgroundColor: palette.surface,
        key: GlobalKey(),
        child: SafeArea(
          child: _Sidebar(
            session: session,
            navItems: navItems,
            activeSection: activeSection,
            busy: _loggingOut,
            canOpenStorage:
                canReadStorage &&
                (session.roleCode == 'SUPER_ADMIN' ||
                    session.roleCode == 'ADMIN_PRIMARY'),
            onSelect: (section) {
              _selectSection(section);
            },
            onOpenStorage: () {
              _selectSection('storage');
            },
            onScanQr: () => context.push('/admin/qr-scan'),
            onChangePassword: () => context.push('/admin/change-password'),
            onGoHome: _goBack,
            onLogout: _loggingOut ? null : _logout,
          ),
        ),
      ),
      body: content,
    );
  }

  Widget _buildSection(
    String section,
    AppPalette palette, {
    required bool canReadContent,
    required bool canReadStorage,
    required bool canManageAccounts,
    required bool canManageAdmins,
    required bool canReadAudit,
  }) {
    final Widget child;
    switch (section) {
      case 'media':
        child = AdminMediaSection(startWithCreate: _openNewMedia);
      case 'genres':
        child = const AdminGenresSection();
      case 'storage':
        child = const AdminStorageSection();
      case 'accounts':
        child = const AdminAccountsSection();
      case 'admins':
        child = const AdminAdminsSection();
      case 'audit':
        child = const AdminAuditSection();
      default:
        child = AdminOverviewSection(
          onOpenSection: _selectSection,
          onNewMedia: () => _selectSection('media', newMedia: true),
          canReadContent: canReadContent,
          canReadStorage: canReadStorage,
          canManageAccounts: canManageAccounts,
          canManageAdmins: canManageAdmins,
          canReadAudit: canReadAudit,
        );
    }

    final width = MediaQuery.sizeOf(context).width;
    final horizontal = width >= 700 ? 28.0 : 16.0;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(horizontal, 20, horizontal, 36),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: child,
        ),
      ),
    );
  }
}

class _NavEntry {
  const _NavEntry(this.id, this.label, this.icon);

  final String id;
  final String label;
  final IconData icon;
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.session,
    required this.navItems,
    required this.activeSection,
    required this.busy,
    required this.canOpenStorage,
    required this.onSelect,
    required this.onOpenStorage,
    required this.onScanQr,
    required this.onChangePassword,
    required this.onGoHome,
    required this.onLogout,
  });

  final AdminSession session;
  final List<_NavEntry> navItems;
  final String activeSection;
  final bool busy;
  final bool canOpenStorage;
  final ValueChanged<String> onSelect;
  final VoidCallback onOpenStorage;
  final VoidCallback onScanQr;
  final VoidCallback onChangePassword;
  final VoidCallback? onGoHome;
  final VoidCallback? onLogout;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final displayName = session.displayName.trim().isEmpty
        ? session.username
        : session.displayName.trim();
    final initial = displayName.trim().isEmpty
        ? 'A'
        : displayName.trim()[0].toUpperCase();

    return Container(
      color: palette.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
            child: Row(
              children: [
                Icon(Icons.play_circle_fill, color: palette.accent, size: 30),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'AnimeDB',
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.4,
                        ),
                      ),
                      Text(
                        'Panel de administración',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: palette.surfaceElevated,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.border),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 17,
                    backgroundColor: palette.accentSoft,
                    child: Text(
                      initial,
                      style: TextStyle(
                        color: palette.accent,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          session.roleName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.accent,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          session.email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final item in navItems)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: _NavItem(
                        entry: item,
                        selected: activeSection == item.id,
                        onTap: () => onSelect(item.id),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: palette.border.withValues(alpha: 0.7)),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (onGoHome != null)
                  _FooterLink(
                    icon: Icons.arrow_back_outlined,
                    label: 'Volver a la app',
                    onTap: onGoHome!,
                  ),
                if (canOpenStorage)
                  _FooterLink(
                    icon: Icons.folder_shared_outlined,
                    label: 'Gestor de vídeos',
                    onTap: onOpenStorage,
                  ),
                _FooterLink(
                  icon: Icons.qr_code_scanner,
                  label: 'Escanear QR',
                  onTap: onScanQr,
                ),
                _FooterLink(
                  icon: Icons.password_outlined,
                  label: 'Cambiar contraseña',
                  onTap: onChangePassword,
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: onLogout,
                  icon: busy
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.logout, size: 17),
                  label: Text(
                    'Cerrar sesión (${session.username})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: palette.textPrimary,
                    side: BorderSide(color: palette.border),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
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

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.entry,
    required this.selected,
    required this.onTap,
  });

  final _NavEntry entry;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = selected ? palette.accent : palette.textSecondary;
    return AppFocusRing(
      borderRadius: BorderRadius.circular(10),
      child: Material(
        color: selected ? palette.accentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          focusColor: palette.focusSoft,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
            child: Row(
              children: [
                Icon(entry.icon, size: 19, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    entry.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? palette.accent : palette.textPrimary,
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    ),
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

class _FooterLink extends StatelessWidget {
  const _FooterLink({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return AppFocusRing(
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        focusColor: palette.focusSoft,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
          child: Row(
            children: [
              Icon(icon, size: 16, color: palette.textSecondary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
