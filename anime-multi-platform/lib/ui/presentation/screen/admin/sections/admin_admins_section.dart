import 'package:anime_multi_platform/app/admin/admin_controller.dart';
import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/core/utils/error_messages.dart';
import 'package:anime_multi_platform/ui/data/models/admin/admin_models.dart';
import 'package:anime_multi_platform/ui/data/repositories/admin/admin_repository.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../widgets/admin_widgets.dart';

/// Gestión de cuentas de administrador con permisos jerárquicos.
class AdminAdminsSection extends StatefulWidget {
  const AdminAdminsSection({super.key});

  @override
  State<AdminAdminsSection> createState() => _AdminAdminsSectionState();
}

class _AdminAdminsSectionState extends State<AdminAdminsSection> {
  // Búsqueda y filtros
  final _search = TextEditingController();
  String _roleFilter = '';
  String _activeFilter = '';

  // Crear
  final _createUsername = TextEditingController();
  final _createEmail = TextEditingController();
  final _createDisplayName = TextEditingController();
  String _createRoleCode = '';
  bool _createMustChange = false;
  bool _createOpen = false;

  // Editar
  final _editEmail = TextEditingController();
  final _editDisplayName = TextEditingController();
  String _editRoleCode = '';
  bool _editMustChange = false;
  int? _editingId;

  List<AdminRole> _roles = const [];
  List<AdminUser> _admins = const [];
  int _page = 0;
  int _totalPages = 0;
  int _totalElements = 0;

  bool _loaded = false;
  bool _loading = true;
  bool _saving = false;
  AdminOneTimePassword? _oneTime;
  bool _copied = false;
  String? _notice;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      _loadRoles();
      _loadAdmins();
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _createUsername.dispose();
    _createEmail.dispose();
    _createDisplayName.dispose();
    _editEmail.dispose();
    _editDisplayName.dispose();
    super.dispose();
  }

  Future<void> _loadRoles() async {
    try {
      final roles = await context.read<AdminRepository>().roles();
      if (!mounted) {
        return;
      }
      setState(() {
        _roles = roles;
        if (roles.isNotEmpty &&
            !roles.any((role) => role.code == _createRoleCode)) {
          _createRoleCode = roles.last.code;
        }
      });
    } catch (_) {
      // Los filtros de rol seguirán disponibles con SUPER_ADMIN.
    }
  }

  Future<void> _loadAdmins() async {
    final repo = context.read<AdminRepository>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await repo.admins(
        search: _search.text,
        role: _roleFilter.isEmpty ? null : _roleFilter,
        active: _activeFilter.isEmpty ? null : _activeFilter == 'true',
        page: _page,
        size: 20,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _admins = page.content;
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
    _loadAdmins();
  }

  void _clearFilters() {
    setState(() {
      _search.clear();
      _roleFilter = '';
      _activeFilter = '';
    });
    _applyFilters();
  }

  void _changePage(int page) {
    if (page < 0 || page >= _totalPages) {
      return;
    }
    setState(() => _page = page);
    _loadAdmins();
  }

  bool _isSelf(AdminUser admin, AdminSession? session) =>
      admin.id == session?.id;

  bool _canManage(AdminUser admin, AdminSession? session) {
    if (session == null || admin.id == session.id) {
      return false;
    }
    return admin.roleCode != 'SUPER_ADMIN' &&
        admin.roleLevel < session.roleLevel;
  }

  String _statusLabel(AdminUser admin) {
    if (admin.lockedUntil != null) {
      return 'Bloqueado temporalmente';
    }
    return admin.active ? 'Activo' : 'Desactivado';
  }

  void _openCreate() {
    setState(() {
      _createOpen = true;
      _editingId = null;
      _oneTime = null;
      _notice = null;
      _error = null;
      _createUsername.clear();
      _createEmail.clear();
      _createDisplayName.clear();
      _createMustChange = false;
      if (_roles.isNotEmpty) {
        _createRoleCode = _roles.last.code;
      }
    });
  }

  Future<void> _create() async {
    if (_saving) {
      return;
    }
    final username = _createUsername.text.trim();
    final email = _createEmail.text.trim();
    final roleCode = _effectiveCreateRole(_roleItems());
    if (username.isEmpty || email.isEmpty || roleCode.isEmpty) {
      setState(() {
        _notice = null;
        _error = 'Completa el usuario, el correo y el rol.';
      });
      return;
    }
    setState(() {
      _saving = true;
      _notice = null;
      _error = null;
    });
    try {
      final response = await context.read<AdminRepository>().createAdmin(
        username: username,
        email: email,
        roleCode: roleCode,
        displayName: _createDisplayName.text.trim(),
        mustChangePassword: _createMustChange,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _createOpen = false;
        _oneTime = response;
        _copied = false;
        _notice = 'Administrador ${response.admin.username} creado.';
        _page = 0;
        _createUsername.clear();
        _createEmail.clear();
        _createDisplayName.clear();
      });
      await _loadAdmins();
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

  void _openEdit(AdminUser admin) {
    setState(() {
      _editingId = admin.id;
      _createOpen = false;
      _oneTime = null;
      _notice = null;
      _error = null;
      _editEmail.text = admin.email;
      _editDisplayName.text = admin.displayName;
      _editRoleCode = admin.roleCode;
      _editMustChange = admin.mustChangePassword;
    });
  }

  void _cancelEdit() {
    setState(() => _editingId = null);
  }

  Future<void> _saveEdit(AdminUser admin) async {
    if (_saving) {
      return;
    }
    final session = context.read<AdminController>().session;
    setState(() {
      _saving = true;
      _notice = null;
      _error = null;
    });
    final roleChanging = _editRoleCode != admin.roleCode;
    final mustChangeChanging =
        _canManage(admin, session) &&
        _editMustChange != admin.mustChangePassword;
    try {
      await context.read<AdminRepository>().updateAdmin(
        admin.id,
        email: _editEmail.text.trim(),
        displayName: _editDisplayName.text.trim(),
        roleCode: roleChanging ? _editRoleCode : null,
        mustChangePassword: mustChangeChanging ? _editMustChange : null,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _editingId = null;
        _notice = 'Administrador ${admin.username} actualizado.';
      });
      await _loadAdmins();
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

  Future<void> _toggleActive(AdminUser admin) async {
    setState(() {
      _notice = null;
      _error = null;
    });
    try {
      await context.read<AdminRepository>().setAdminActive(
        admin.id,
        !admin.active,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _notice = admin.active
            ? 'Administrador ${admin.username} desactivado.'
            : 'Administrador ${admin.username} reactivado.';
      });
      await _loadAdmins();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _error = messageFromError(error));
    }
  }

  Future<void> _resetPassword(AdminUser admin) async {
    setState(() {
      _notice = null;
      _error = null;
      _oneTime = null;
      _copied = false;
    });
    try {
      final response = await context.read<AdminRepository>().resetAdminPassword(
        admin.id,
        mustChangePassword: false,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _oneTime = response;
        _notice = 'Contraseña de ${admin.username} restablecida.';
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _error = messageFromError(error));
    }
  }

  Future<void> _copyPassword() async {
    final password = _oneTime?.password;
    if (password == null) {
      return;
    }
    try {
      await Clipboard.setData(ClipboardData(text: password));
      if (!mounted) {
        return;
      }
      setState(() => _copied = true);
      await Future<void>.delayed(const Duration(seconds: 2));
      if (mounted) {
        setState(() => _copied = false);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _copied = false);
      }
    }
  }

  List<DropdownMenuItem<String>> _roleItems({AdminUser? editing}) {
    final items = <DropdownMenuItem<String>>[];
    if (editing == null && _roles.isEmpty) {
      items.add(
        const DropdownMenuItem(
          value: '',
          enabled: false,
          child: Text('Cargando roles…'),
        ),
      );
    }
    for (final role in _roles) {
      if (editing == null ||
          role.code != 'ADMIN_PRIMARY' ||
          editing.roleCode == 'ADMIN_PRIMARY') {
        items.add(
          DropdownMenuItem(
            value: role.code,
            child: Text(
              '${role.name} (nivel ${role.level})',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
      }
    }
    if (editing == null) {
      items.add(
        const DropdownMenuItem(
          value: 'SUPER_ADMIN',
          enabled: false,
          child: Text('Superadministrador'),
        ),
      );
    } else if (!items.any((item) => item.value == editing.roleCode)) {
      items.add(
        DropdownMenuItem(
          value: editing.roleCode,
          enabled: false,
          child: Text(editing.roleName),
        ),
      );
    }
    return items;
  }

  String _effectiveCreateRole(List<DropdownMenuItem<String>> items) {
    if (items.any((item) => item.value == _createRoleCode)) {
      return _createRoleCode;
    }
    final enabled = items.where((item) => item.enabled).toList();
    for (final item in enabled.reversed) {
      if (item.value != null) {
        return item.value!;
      }
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final session = context.watch<AdminController>().session;
    AdminUser? editing;
    if (_editingId != null) {
      for (final admin in _admins) {
        if (admin.id == _editingId) {
          editing = admin;
          break;
        }
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminSectionHeader(
          title: 'Administradores',
          description: 'Solo el superadministrador y el administrador principal pueden gestionar cuentas. Las cuentas se desactivan, nunca se borran, para conservar la auditoría.',
          actions: [
            if (session?.can('ADMIN_MANAGE') == true)
              AdminButton(
                label: 'Nuevo administrador',
                icon: Icons.person_add_alt_1,
                onPressed: _openCreate,
              ),
          ],
        ),
        if (_oneTime != null) _buildOneTimeCard(palette),
        if (_notice != null) AdminBanner(message: _notice!, isError: false),
        if (_error != null) AdminBanner(message: _error!),
        if (_createOpen) _buildCreateCard(palette),
        if (editing != null) _buildEditCard(palette, editing, session),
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
                        hint: 'Usuario, correo o nombre…',
                        icon: Icons.search,
                        onSubmitted: (_) => _applyFilters(),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 220,
                    child: AdminField(
                      label: 'Rol',
                      child: AdminDropdown<String>(
                        value: _roleFilter,
                        items: [
                          const DropdownMenuItem(
                            value: '',
                            child: Text('Todos los roles'),
                          ),
                          for (final role in _roles)
                            DropdownMenuItem(
                              value: role.code,
                              child: Text(
                                role.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          if (!_roles.any((role) => role.code == 'SUPER_ADMIN'))
                            const DropdownMenuItem(
                              value: 'SUPER_ADMIN',
                              child: Text('Superadministrador'),
                            ),
                        ],
                        onChanged: (value) =>
                            setState(() => _roleFilter = value),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 200,
                    child: AdminField(
                      label: 'Estado',
                      child: AdminDropdown<String>(
                        value: _activeFilter,
                        items: const [
                          DropdownMenuItem(
                            value: '',
                            child: Text('Todos los estados'),
                          ),
                          DropdownMenuItem(
                            value: 'true',
                            child: Text('Activos'),
                          ),
                          DropdownMenuItem(
                            value: 'false',
                            child: Text('Desactivados'),
                          ),
                        ],
                        onChanged: (value) =>
                            setState(() => _activeFilter = value),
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
                  AdminButton(
                    label: 'Actualizar',
                    icon: Icons.refresh,
                    secondary: true,
                    small: true,
                    onPressed: _loading ? null : _loadAdmins,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildTable(palette, session),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOneTimeCard(AppPalette palette) {
    final created = _oneTime!;
    return AdminCard(
      title: 'Contraseña de un solo uso',
      subtitle:
          'Esta contraseña no volverá a mostrarse y no se incluye en el correo. Entrégasela a ${created.admin.username} por un canal seguro.',
      trailing: AdminLinkButton(
        label: 'Cerrar',
        muted: true,
        onPressed: () => setState(() => _oneTime = null),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.border),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SelectableText(
                  created.password,
                  style: TextStyle(
                    color: palette.accent,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'monospace',
                    letterSpacing: 0.6,
                  ),
                ),
                AdminButton(
                  label: _copied ? 'Copiada' : 'Copiar',
                  icon: _copied ? Icons.check : Icons.copy,
                  secondary: true,
                  small: true,
                  onPressed: _copyPassword,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            created.admin.mustChangePassword
                ? 'El administrador deberá cambiarla en su primer acceso.'
                : 'La contraseña es permanente; el administrador puede cambiarla voluntariamente.',
            style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
          ),
        ],
      ),
    );
  }

  Widget _buildCreateCard(AppPalette palette) {
    final items = _roleItems();
    final roleValue = _effectiveCreateRole(items);
    return AdminCard(
      title: 'Nuevo administrador',
      subtitle:
          'Se generará una contraseña aleatoria y se mostrará una sola vez.',
      trailing: AdminLinkButton(
        label: 'Cancelar',
        onPressed: () => setState(() => _createOpen = false),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AdminFormGrid(
            children: [
              AdminField(
                label: 'Usuario',
                child: AdminInput(
                  controller: _createUsername,
                  hint: 'usuario.admin',
                  icon: Icons.person_outline,
                ),
              ),
              AdminField(
                label: 'Correo',
                child: AdminInput(
                  controller: _createEmail,
                  hint: 'admin@ejemplo.com',
                  icon: Icons.mail_outline,
                  keyboardType: TextInputType.emailAddress,
                ),
              ),
              AdminField(
                label: 'Nombre visible',
                child: AdminInput(
                  controller: _createDisplayName,
                  hint: 'Nombre del administrador',
                  icon: Icons.badge_outlined,
                ),
              ),
              AdminField(
                label: 'Rol',
                child: AdminDropdown<String>(
                  value: roleValue,
                  items: items,
                  onChanged: (value) => setState(() => _createRoleCode = value),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AdminCheckbox(
            value: _createMustChange,
            onChanged: (value) => setState(() => _createMustChange = value),
            label: 'Debe cambiar la contraseña en el primer acceso',
          ),
          const SizedBox(height: 14),
          AdminButton(
            label: 'Crear administrador',
            icon: Icons.person_add_alt_1,
            busy: _saving,
            onPressed: _create,
          ),
        ],
      ),
    );
  }

  Widget _buildEditCard(
    AppPalette palette,
    AdminUser admin,
    AdminSession? session,
  ) {
    final canManage = _canManage(admin, session);
    final isSelf = _isSelf(admin, session);
    final roleLocked = isSelf || admin.roleCode == 'SUPER_ADMIN';
    final items = _roleItems(editing: admin);
    final selectedRole = items.any((item) => item.value == _editRoleCode)
        ? _editRoleCode
        : admin.roleCode;

    return AdminCard(
      title: 'Editar administrador: ${admin.username}',
      subtitle: 'Actualiza el correo, el nombre visible o el rol de la cuenta.',
      trailing: AdminLinkButton(
        label: 'Cancelar edición',
        onPressed: _cancelEdit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AdminFormGrid(
            children: [
              AdminField(
                label: 'Correo',
                child: AdminInput(
                  controller: _editEmail,
                  hint: 'admin@ejemplo.com',
                  icon: Icons.mail_outline,
                  keyboardType: TextInputType.emailAddress,
                ),
              ),
              AdminField(
                label: 'Nombre visible',
                child: AdminInput(
                  controller: _editDisplayName,
                  hint: 'Nombre del administrador',
                  icon: Icons.badge_outlined,
                ),
              ),
              AdminField(
                label: 'Rol',
                child: AdminDropdown<String>(
                  value: selectedRole,
                  items: items,
                  enabled: !roleLocked,
                  onChanged: (value) => setState(() => _editRoleCode = value),
                ),
              ),
            ],
          ),
          if (canManage) ...[
            const SizedBox(height: 12),
            AdminCheckbox(
              value: _editMustChange,
              onChanged: (value) => setState(() => _editMustChange = value),
              label: 'Debe cambiar la contraseña',
            ),
          ],
          const SizedBox(height: 14),
          AdminButton(
            label: 'Guardar cambios',
            icon: Icons.save_outlined,
            busy: _saving,
            onPressed: () => _saveEdit(admin),
          ),
        ],
      ),
    );
  }

  Widget _buildTable(AppPalette palette, AdminSession? session) {
    if (_loading) {
      return const AdminLoading(message: 'Cargando administradores...');
    }
    if (_admins.isEmpty) {
      return const AdminEmptyState(
        icon: Icons.admin_panel_settings_outlined,
        title: 'Sin administradores',
        message: 'No hay administradores que coincidan con los filtros.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminDataTable(
          minWidth: 880,
          columns: const [
            AdminTableColumn('Administrador', flex: 3),
            AdminTableColumn('Rol', flex: 2),
            AdminTableColumn('Estado', flex: 2),
            AdminTableColumn('Último acceso', flex: 2),
            AdminTableColumn('', width: 270),
          ],
          rows: [
            for (final admin in _admins) _buildRow(palette, admin, session),
          ],
        ),
        AdminPagination(
          page: _page,
          totalPages: _totalPages,
          totalElements: _totalElements,
          itemLabel: 'administrador(es)',
          onPage: _changePage,
        ),
      ],
    );
  }

  List<Widget> _buildRow(
    AppPalette palette,
    AdminUser admin,
    AdminSession? session,
  ) {
    final isSelf = _isSelf(admin, session);
    final canManage = _canManage(admin, session);
    final locked = admin.lockedUntil != null;
    final statusColor = locked
        ? const Color(0xFFFFB300)
        : admin.active
        ? const Color(0xFF4CAF50)
        : const Color(0xFF9E9E9E);

    final actions = <Widget>[];
    if (_editingId == admin.id) {
      actions.add(
        AdminLinkButton(label: 'Cancelar edición', onPressed: _cancelEdit),
      );
    } else {
      if (isSelf || canManage) {
        actions.add(
          AdminLinkButton(label: 'Editar', onPressed: () => _openEdit(admin)),
        );
      }
      if (canManage && !admin.active) {
        actions.add(
          AdminLinkButton(
            label: 'Reactivar',
            onPressed: () => _toggleActive(admin),
          ),
        );
      }
      if (canManage && admin.active) {
        actions.add(
          AdminLinkButton(
            label: 'Desactivar',
            danger: true,
            onPressed: () => _toggleActive(admin),
          ),
        );
      }
      if (canManage) {
        actions.add(
          AdminLinkButton(
            label: 'Nueva contraseña',
            onPressed: () => _resetPassword(admin),
          ),
        );
      }
    }

    return [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: [
              Text(
                admin.username,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (isSelf) const AdminBadge(text: 'Tú', outlined: true),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            '${admin.displayName.trim().isEmpty ? '—' : admin.displayName} · ${admin.email}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: palette.textSecondary, fontSize: 12),
          ),
        ],
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          AdminBadge(
            text: admin.roleName,
            color: admin.roleCode == 'SUPER_ADMIN'
                ? const Color(0xFFFFB300)
                : palette.accent,
          ),
          const SizedBox(height: 3),
          Text(
            'Nivel ${admin.roleLevel}',
            style: TextStyle(color: palette.textSecondary, fontSize: 11.5),
          ),
        ],
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          AdminBadge(text: _statusLabel(admin), color: statusColor),
          if (admin.mustChangePassword) ...[
            const SizedBox(height: 3),
            Text(
              'Debe cambiar contraseña',
              style: TextStyle(color: palette.textSecondary, fontSize: 11),
            ),
          ],
        ],
      ),
      Text(
        admin.lastLoginAt == null
            ? 'Nunca'
            : formatAdminDateTime(admin.lastLoginAt),
        style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
      ),
      actions.isEmpty
          ? Text('—', style: TextStyle(color: palette.textSecondary))
          : Wrap(spacing: 2, runSpacing: 2, children: actions),
    ];
  }
}
