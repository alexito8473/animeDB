import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/core/utils/error_messages.dart';
import 'package:anime_multi_platform/ui/data/models/account/account_models.dart';
import 'package:anime_multi_platform/ui/data/models/admin/admin_models.dart';
import 'package:anime_multi_platform/ui/data/models/catalog/catalog_models.dart';
import 'package:anime_multi_platform/ui/data/repositories/admin/admin_repository.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../widgets/admin_widgets.dart';

const _allowedMaxAges = <int?>[null, 0, 7, 13, 16, 18];
const _noMaxAgeValue = -1;

String _accountStatusLabel(String status) {
  return switch (status) {
    'ACTIVE' => 'Activa',
    'SUSPENDED' => 'Suspendida',
    'DELETED' => 'Eliminada',
    _ => status,
  };
}

String _maxAgeLabel(int? value) {
  return switch (value) {
    null => 'Sin límite',
    0 => 'Todo público',
    _ => '$value años',
  };
}

class _ProfileDraft {
  _ProfileDraft({
    this.id,
    required String name,
    required this.kids,
    required this.maxAge,
    required String language,
  }) : name = TextEditingController(text: name),
       language = TextEditingController(text: language);

  final int? id;
  final TextEditingController name;
  final TextEditingController language;
  bool kids;
  int? maxAge;

  bool get isNew => id == null;

  void dispose() {
    name.dispose();
    language.dispose();
  }
}

class _PasswordResetInput {
  const _PasswordResetInput({
    required this.mode,
    required this.mustChangePassword,
    this.password,
  });

  final String mode;
  final String? password;
  final bool mustChangePassword;
}

/// Gestión de cuentas de usuario: datos, perfiles, estado, contraseñas y
/// actividad.
class AdminAccountsSection extends StatefulWidget {
  const AdminAccountsSection({super.key});

  @override
  State<AdminAccountsSection> createState() => _AdminAccountsSectionState();
}

class _AdminAccountsSectionState extends State<AdminAccountsSection> {
  final _search = TextEditingController();
  String _statusFilter = '';

  List<AdminAccountSummary> _accounts = const [];
  int _page = 0;
  int _totalPages = 0;
  int _totalElements = 0;
  bool _loaded = false;
  bool _loading = true;
  bool _saving = false;
  int? _busyAccountId;
  String? _notice;
  String? _error;

  int? _editingId;
  AdminAccountDetail? _editing;
  bool _loadingDetail = false;
  final _editEmail = TextEditingController();
  final _editName = TextEditingController();
  bool _editEmailVerified = false;
  final List<_ProfileDraft> _profiles = [];

  AccountSummary? _activitySummary;
  List<MediaSummaryModel> _activityFavorites = const [];
  List<RatedMedia> _activityRatings = const [];
  List<WatchProgress> _activityHistory = const [];
  List<WatchProgress> _activityContinueWatching = const [];
  bool _activityLoading = false;
  String? _activityError;

  AdminAccountPasswordReset? _passwordReset;
  bool _copied = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      _loadAccounts();
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _editEmail.dispose();
    _editName.dispose();
    for (final profile in _profiles) {
      profile.dispose();
    }
    super.dispose();
  }

  Future<void> _loadAccounts() async {
    final repo = context.read<AdminRepository>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await repo.accounts(
        search: _search.text,
        status: _statusFilter.isEmpty ? null : _statusFilter,
        page: _page,
        size: 20,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _accounts = page.content;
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
    _loadAccounts();
  }

  void _clearFilters() {
    setState(() {
      _search.clear();
      _statusFilter = '';
    });
    _applyFilters();
  }

  void _changePage(int page) {
    if (page < 0 || page >= _totalPages) {
      return;
    }
    setState(() => _page = page);
    _loadAccounts();
  }

  void _replaceProfiles(Iterable<AdminProfile> profiles) {
    for (final profile in _profiles) {
      profile.dispose();
    }
    _profiles
      ..clear()
      ..addAll(
        profiles.map(
          (profile) => _ProfileDraft(
            id: profile.id,
            name: profile.name,
            kids: profile.kids,
            maxAge: profile.maxAge,
            language: profile.language,
          ),
        ),
      );
  }

  void _disposeProfiles() {
    for (final profile in _profiles) {
      profile.dispose();
    }
    _profiles.clear();
  }

  Future<void> _openEdit(AdminAccountSummary summary) async {
    final repo = context.read<AdminRepository>();
    setState(() {
      _editingId = summary.id;
      _editing = null;
      _loadingDetail = true;
      _activityLoading = true;
      _activityError = null;
      _activitySummary = null;
      _activityFavorites = const [];
      _activityRatings = const [];
      _activityHistory = const [];
      _activityContinueWatching = const [];
      _notice = null;
      _error = null;
      _passwordReset = null;
      _copied = false;
      _disposeProfiles();
    });

    try {
      final detail = await repo.account(summary.id);
      if (!mounted || _editingId != summary.id) {
        return;
      }
      setState(() {
        _editing = detail;
        _loadingDetail = false;
        _editEmail.text = detail.email;
        _editName.text = detail.accountName ?? '';
        _editEmailVerified = detail.emailVerified;
        _replaceProfiles(detail.profiles);
      });
    } catch (error) {
      if (!mounted || _editingId != summary.id) {
        return;
      }
      setState(() {
        _loadingDetail = false;
        _activityLoading = false;
        _editingId = null;
        _error = messageFromError(error);
      });
      return;
    }

    try {
      final results = await Future.wait<Object>([
        repo.accountSummary(summary.id),
        repo.accountFavorites(summary.id),
        repo.accountRatings(summary.id),
        repo.accountHistory(summary.id),
        repo.accountContinueWatching(summary.id),
      ]);
      if (!mounted || _editingId != summary.id) {
        return;
      }
      setState(() {
        _activitySummary = results[0] as AccountSummary;
        _activityFavorites = results[1] as List<MediaSummaryModel>;
        _activityRatings = results[2] as List<RatedMedia>;
        _activityHistory = results[3] as List<WatchProgress>;
        _activityContinueWatching = results[4] as List<WatchProgress>;
        _activityLoading = false;
      });
    } catch (error) {
      if (!mounted || _editingId != summary.id) {
        return;
      }
      setState(() {
        _activityLoading = false;
        _activityError = messageFromError(error);
      });
    }
  }

  void _cancelEdit() {
    setState(() {
      _editingId = null;
      _editing = null;
      _loadingDetail = false;
      _activityLoading = false;
      _activityError = null;
      _disposeProfiles();
    });
  }

  void _addProfile() {
    setState(() {
      _profiles.add(
        _ProfileDraft(
          name: '',
          kids: false,
          maxAge: null,
          language: 'es',
        ),
      );
    });
  }

  void _removeNewProfile(_ProfileDraft draft) {
    if (!draft.isNew) {
      return;
    }
    setState(() {
      _profiles.remove(draft);
      draft.dispose();
    });
  }

  Future<void> _saveEdit(AdminAccountDetail account) async {
    if (_saving) {
      return;
    }
    final email = _editEmail.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() {
        _notice = null;
        _error = 'Escribe un correo electrónico válido.';
      });
      return;
    }
    if (_profiles.isEmpty) {
      setState(() {
        _notice = null;
        _error = 'La cuenta debe conservar al menos un perfil.';
      });
      return;
    }
    final names = <String>{};
    final payload = <Map<String, dynamic>>[];
    for (final draft in _profiles) {
      final name = draft.name.text.trim();
      if (name.isEmpty) {
        setState(() {
          _notice = null;
          _error = 'El nombre del perfil es obligatorio.';
        });
        return;
      }
      final key = name.toLowerCase();
      if (!names.add(key)) {
        setState(() {
          _notice = null;
          _error = 'Ya existe un perfil con el nombre «$name».';
        });
        return;
      }
      final language = draft.language.text.trim();
      if (language.isEmpty || language.length > 10) {
        setState(() {
          _notice = null;
          _error = 'El idioma del perfil es obligatorio y no puede superar 10 caracteres.';
        });
        return;
      }
      payload.add({
        if (draft.id != null) 'id': draft.id,
        'name': name,
        'kids': draft.kids,
        'maxAge': draft.maxAge,
        'language': language,
      });
    }

    setState(() {
      _saving = true;
      _notice = null;
      _error = null;
    });
    try {
      final updated = await context.read<AdminRepository>().updateAccount(
        account.id,
        email: email,
        accountName: _editName.text.trim(),
        emailVerified: _editEmailVerified,
        profiles: payload,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _editingId = null;
        _editing = null;
        _disposeProfiles();
        _notice = 'Cuenta ${updated.email} actualizada.';
      });
      await _loadAccounts();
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

  Future<void> _runAction(
    AdminAccountSummary account,
    Future<AdminAccountDetail> Function(AdminRepository repo) action,
    String successMessage,
  ) async {
    if (_busyAccountId != null) {
      return;
    }
    setState(() {
      _busyAccountId = account.id;
      _notice = null;
      _error = null;
      _passwordReset = null;
      _copied = false;
    });
    try {
      final updated = await action(context.read<AdminRepository>());
      if (!mounted) {
        return;
      }
      setState(() {
        _busyAccountId = null;
        _notice = successMessage;
        if (_editingId == updated.id) {
          _editing = updated;
        }
      });
      await _loadAccounts();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _busyAccountId = null;
        _error = messageFromError(error);
      });
    }
  }

  Future<void> _suspend(AdminAccountSummary account) async {
    final confirmed = await showAdminConfirm(
      context,
      title: 'Suspender cuenta',
      message:
          'Se cerrarán todas las sesiones de ${account.email}. La cuenta se conserva y puede reactivarse cuando quieras.',
      confirmLabel: 'Suspender',
      danger: false,
    );
    if (!confirmed || !mounted) {
      return;
    }
    await _runAction(
      account,
      (repo) => repo.suspendAccount(account.id),
      'Cuenta ${account.email} suspendida.',
    );
  }

  Future<void> _reactivate(AdminAccountSummary account) async {
    await _runAction(
      account,
      (repo) => repo.reactivateAccount(account.id),
      'Cuenta ${account.email} reactivada.',
    );
  }

  Future<void> _delete(AdminAccountSummary account) async {
    final confirmed = await showAdminConfirm(
      context,
      title: 'Eliminar cuenta',
      message:
          'La cuenta se marcará como eliminada y se cerrarán sus sesiones. El historial se conserva y podrás reactivarla más adelante.',
      confirmLabel: 'Eliminar cuenta',
    );
    if (!confirmed || !mounted) {
      return;
    }
    await _runAction(
      account,
      (repo) => repo.deleteAccount(account.id),
      'Cuenta ${account.email} eliminada. El historial se conserva.',
    );
  }

  Future<void> _revokeSessions(AdminAccountSummary account) async {
    final confirmed = await showAdminConfirm(
      context,
      title: 'Revocar sesiones',
      message:
          'Se cerrarán todas las sesiones abiertas de ${account.email} en todos los dispositivos.',
      confirmLabel: 'Revocar sesiones',
      danger: false,
    );
    if (!confirmed || !mounted) {
      return;
    }
    await _runAction(
      account,
      (repo) => repo.revokeAccountSessions(account.id),
      'Sesiones de ${account.email} revocadas.',
    );
  }

  Future<void> _togglePasswordChange(
    AdminAccountSummary account, {
    required bool mustChange,
  }) async {
    await _runAction(
      account,
      (repo) => repo.forceAccountPasswordChange(
        account.id,
        mustChangePassword: mustChange,
      ),
      mustChange
          ? 'Se exigirá un cambio de contraseña a ${account.email} en su próximo acceso.'
          : 'Se ha quitado el cambio obligatorio de contraseña a ${account.email}.',
    );
  }

  Future<void> _resetPassword(
    AdminAccountSummary account, {
    required String status,
  }) async {
    if (status == 'DELETED') {
      setState(() {
        _notice = null;
        _error =
            'Reactiva la cuenta antes de restablecer la contraseña.';
      });
      return;
    }
    final input = await showDialog<_PasswordResetInput>(
      context: context,
      builder: (dialogContext) => _PasswordResetDialog(
        accountLabel: account.displayName == account.email
            ? account.email
            : '${account.displayName} · ${account.email}',
      ),
    );
    if (input == null || !mounted) {
      return;
    }
    setState(() {
      _busyAccountId = account.id;
      _notice = null;
      _error = null;
      _passwordReset = null;
      _copied = false;
    });
    try {
      final result = await context.read<AdminRepository>().resetAccountPassword(
        account.id,
        mode: input.mode,
        password: input.password,
        mustChangePassword: input.mustChangePassword,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _busyAccountId = null;
        _passwordReset = result;
        _notice = 'Contraseña de ${account.email} restablecida.';
        if (_editingId == account.id) {
          _editing = result.account;
        }
      });
      await _loadAccounts();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _busyAccountId = null;
        _error = messageFromError(error);
      });
    }
  }

  Future<void> _copyPassword() async {
    final password = _passwordReset?.password;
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

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final account = _editing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminSectionHeader(
          title: 'Usuarios',
          description:
              'Gestiona las cuentas públicas, sus perfiles, contraseñas y sesiones. Las cuentas eliminadas conservan su historial y pueden reactivarse.',
        ),
        if (_passwordReset != null) _buildOneTimeCard(palette),
        if (_notice != null) AdminBanner(message: _notice!, isError: false),
        if (_error != null) AdminBanner(message: _error!),
        if (_editingId != null) _buildEditCard(palette, account),
        if (account != null) _buildActivityCard(palette, account),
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
                    width: 280,
                    child: AdminField(
                      label: 'Buscar',
                      child: AdminInput(
                        controller: _search,
                        hint: 'Correo o nombre de cuenta…',
                        icon: Icons.search,
                        onSubmitted: (_) => _applyFilters(),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 220,
                    child: AdminField(
                      label: 'Estado',
                      child: AdminDropdown<String>(
                        value: _statusFilter,
                        items: const [
                          DropdownMenuItem(
                            value: '',
                            child: Text('Todos los estados'),
                          ),
                          DropdownMenuItem(value: 'ACTIVE', child: Text('Activas')),
                          DropdownMenuItem(
                            value: 'SUSPENDED',
                            child: Text('Suspendidas'),
                          ),
                          DropdownMenuItem(
                            value: 'DELETED',
                            child: Text('Eliminadas'),
                          ),
                        ],
                        onChanged: (value) =>
                            setState(() => _statusFilter = value),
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
                    onPressed: _loading ? null : _loadAccounts,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildTable(palette),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOneTimeCard(AppPalette palette) {
    final result = _passwordReset!;
    final generated = result.password;
    if (generated == null) {
      return const SizedBox.shrink();
    }
    return AdminCard(
      title: 'Contraseña de un solo uso',
      subtitle:
          'Esta contraseña no volverá a mostrarse y no se incluye en el correo. Entrégasela a ${result.account.email} por un canal seguro.',
      trailing: AdminLinkButton(
        label: 'Cerrar',
        muted: true,
        onPressed: () => setState(() => _passwordReset = null),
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
                  generated,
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
            result.account.mustChangePassword
                ? 'El usuario deberá cambiarla en su próximo acceso.'
                : 'La contraseña es permanente; el usuario puede cambiarla voluntariamente.',
            style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
          ),
        ],
      ),
    );
  }

  Widget _buildEditCard(AppPalette palette, AdminAccountDetail? account) {
    if (account == null) {
      return AdminCard(
        title: 'Editar cuenta',
        trailing: AdminLinkButton(
          label: 'Cancelar',
          onPressed: _cancelEdit,
        ),
        child: _loadingDetail
            ? const AdminLoading(message: 'Cargando cuenta...')
            : const SizedBox.shrink(),
      );
    }

    final deleted = account.status == 'DELETED';
    return AdminCard(
      title: 'Editar cuenta: ${account.email}',
      subtitle:
          'Actualiza el correo, el nombre, la verificación y los perfiles de la cuenta. Los perfiles omitidos no se eliminan.',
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
                label: 'Correo electrónico',
                child: AdminInput(
                  controller: _editEmail,
                  hint: 'usuario@ejemplo.com',
                  icon: Icons.mail_outline,
                  keyboardType: TextInputType.emailAddress,
                ),
              ),
              AdminField(
                label: 'Nombre de la cuenta',
                child: AdminInput(
                  controller: _editName,
                  hint: 'Nombre visible (opcional)',
                  icon: Icons.badge_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AdminCheckbox(
            value: _editEmailVerified,
            onChanged: (value) =>
                setState(() => _editEmailVerified = value),
            label: 'Correo verificado',
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Perfiles',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              AdminButton(
                label: 'Añadir perfil',
                icon: Icons.add,
                secondary: true,
                small: true,
                onPressed: _addProfile,
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < _profiles.length; i++)
            _buildProfileEditor(palette, i, _profiles[i]),
          const SizedBox(height: 8),
          if (deleted)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                'La cuenta está eliminada. Reactívala para poder restablecer su contraseña o suspenderla.',
                style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
              ),
            ),
          AdminButton(
            label: 'Guardar cambios',
            icon: Icons.save_outlined,
            busy: _saving,
            onPressed: () => _saveEdit(account),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileEditor(
    AppPalette palette,
    int index,
    _ProfileDraft draft,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  draft.isNew
                      ? 'Perfil nuevo ${index + 1}'
                      : 'Perfil #${draft.id}',
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (draft.isNew)
                AdminLinkButton(
                  label: 'Quitar',
                  danger: true,
                  onPressed: () => _removeNewProfile(draft),
                ),
            ],
          ),
          const SizedBox(height: 8),
          AdminFormGrid(
            spacing: 12,
            children: [
              AdminField(
                label: 'Nombre del perfil',
                child: AdminInput(
                  controller: draft.name,
                  hint: 'Nombre del perfil',
                  icon: Icons.account_circle_outlined,
                ),
              ),
              AdminField(
                label: 'Idioma',
                child: AdminInput(
                  controller: draft.language,
                  hint: 'es',
                  icon: Icons.language_outlined,
                ),
              ),
              AdminField(
                label: 'Edad máxima',
                child: AdminDropdown<int>(
                  key: ValueKey('max-age-${identityHashCode(draft)}'),
                  value: draft.maxAge ?? _noMaxAgeValue,
                  items: [
                    for (final age in _allowedMaxAges)
                      DropdownMenuItem(
                        value: age ?? _noMaxAgeValue,
                        child: Text(_maxAgeLabel(age)),
                      ),
                  ],
                  onChanged: (value) => setState(
                    () => draft.maxAge =
                        value == _noMaxAgeValue ? null : value,
                  ),
                ),
              ),
              AdminField(
                label: 'Contenido infantil',
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: AdminCheckbox(
                    value: draft.kids,
                    onChanged: (value) =>
                        setState(() => draft.kids = value),
                    label: 'Solo para niños',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActivityCard(AppPalette palette, AdminAccountDetail account) {
    if (_loadingDetail) {
      return const SizedBox.shrink();
    }
    return AdminCard(
      title: 'Actividad de ${account.email}',
      subtitle: 'Resumen de favoritos, valoraciones e historial de visionado.',
      child: _activityLoading
          ? const AdminLoading(message: 'Cargando actividad...')
          : _activityError != null
          ? AdminBanner(message: _activityError!)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_activitySummary != null)
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _ActivityStat(
                        label: 'Favoritos',
                        value: _activitySummary!.favorites,
                      ),
                      _ActivityStat(
                        label: 'Valoraciones',
                        value: _activitySummary!.mediaRatings,
                      ),
                      _ActivityStat(
                        label: 'Episodios vistos',
                        value: _activitySummary!.episodesCompleted,
                      ),
                      _ActivityStat(
                        label: 'En curso',
                        value: _activitySummary!.inProgress,
                      ),
                    ],
                  ),
                const SizedBox(height: 14),
                _ActivityList(
                  title: 'Favoritos (${_activityFavorites.length})',
                  entries: [
                    for (final media in _activityFavorites) media.title,
                  ],
                  palette: palette,
                ),
                _ActivityList(
                  title: 'Valoraciones (${_activityRatings.length})',
                  entries: [
                    for (final rated in _activityRatings)
                      '${rated.media.title} · ${rated.rating}/5',
                  ],
                  palette: palette,
                ),
                _ActivityList(
                  title: 'Continuar viendo (${_activityContinueWatching.length})',
                  entries: [
                    for (final item in _activityContinueWatching)
                      _progressText(item),
                  ],
                  palette: palette,
                ),
                _ActivityList(
                  title: 'Historial (${_activityHistory.length})',
                  entries: [
                    for (final item in _activityHistory) _progressText(item),
                  ],
                  palette: palette,
                ),
              ],
            ),
    );
  }

  String _progressText(WatchProgress item) {
    final state = item.completed ? 'Visto' : '${item.percent}%';
    return '${item.mediaTitle} · ${item.label} · $state';
  }

  Widget _buildTable(AppPalette palette) {
    if (_loading) {
      return const AdminLoading(message: 'Cargando usuarios...');
    }
    if (_accounts.isEmpty) {
      return const AdminEmptyState(
        icon: Icons.people_outline,
        title: 'Sin usuarios',
        message: 'No hay cuentas de usuario que coincidan con los filtros.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminDataTable(
          minWidth: 1180,
          columns: const [
            AdminTableColumn('Usuario', flex: 3),
            AdminTableColumn('Estado', flex: 2),
            AdminTableColumn('Verificación', flex: 2),
            AdminTableColumn('Último acceso', flex: 2),
            AdminTableColumn('Alta', flex: 2),
            AdminTableColumn('', width: 390),
          ],
          rows: [
            for (final account in _accounts) _buildRow(palette, account),
          ],
        ),
        AdminPagination(
          page: _page,
          totalPages: _totalPages,
          totalElements: _totalElements,
          itemLabel: 'usuario(s)',
          onPage: _changePage,
        ),
      ],
    );
  }

  List<Widget> _buildRow(AppPalette palette, AdminAccountSummary account) {
    final statusColor = switch (account.status) {
      'ACTIVE' => const Color(0xFF4CAF50),
      'SUSPENDED' => const Color(0xFFFFB300),
      _ => const Color(0xFF9E9E9E),
    };
    final deleted = account.status == 'DELETED';
    final busy = _busyAccountId == account.id;
    final actions = <Widget>[
      AdminLinkButton(
        label: _editingId == account.id ? 'Editando' : 'Editar',
        onPressed: _editingId == account.id
            ? _cancelEdit
            : () => _openEdit(account),
      ),
      if (account.status == 'ACTIVE')
        AdminLinkButton(
          label: 'Suspender',
          danger: true,
          onPressed: busy ? null : () => _suspend(account),
        ),
      if (account.status == 'SUSPENDED' || deleted)
        AdminLinkButton(
          label: 'Reactivar',
          onPressed: busy ? null : () => _reactivate(account),
        ),
      if (!deleted)
        AdminLinkButton(
          label: 'Contraseña',
          onPressed: busy
              ? null
              : () => _resetPassword(account, status: account.status),
        ),
      if (!deleted || account.mustChangePassword)
        AdminLinkButton(
          label: account.mustChangePassword
              ? 'Quitar cambio obligatorio'
              : 'Exigir cambio de contraseña',
          onPressed: busy
              ? null
              : () => _togglePasswordChange(
                  account,
                  mustChange: !account.mustChangePassword,
                ),
        ),
      AdminLinkButton(
        label: 'Revocar sesiones',
        onPressed: busy ? null : () => _revokeSessions(account),
      ),
      if (!deleted)
        AdminLinkButton(
          label: 'Eliminar',
          danger: true,
          onPressed: busy ? null : () => _delete(account),
        ),
    ];

    return [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            account.accountName?.trim().isNotEmpty == true
                ? account.accountName!.trim()
                : 'Sin nombre',
            style: TextStyle(
              color: palette.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            account.email,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: palette.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 3),
          Text(
            'ID ${account.id}',
            style: TextStyle(color: palette.textSecondary, fontSize: 11),
          ),
        ],
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          AdminBadge(
            text: _accountStatusLabel(account.status),
            color: statusColor,
          ),
          if (account.mustChangePassword) ...[
            const SizedBox(height: 3),
            Text(
              'Debe cambiar contraseña',
              style: TextStyle(color: palette.textSecondary, fontSize: 11),
            ),
          ],
        ],
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          AdminBadge(
            text: account.emailVerified ? 'Verificado' : 'Pendiente',
            color: account.emailVerified
                ? const Color(0xFF4CAF50)
                : const Color(0xFFFFB300),
            outlined: !account.emailVerified,
          ),
        ],
      ),
      Text(
        account.lastLoginAt == null
            ? 'Nunca'
            : formatAdminDateTime(account.lastLoginAt),
        style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
      ),
      Text(
        formatAdminDateTime(account.createdAt),
        style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
      ),
      actions.isEmpty
          ? Text('—', style: TextStyle(color: palette.textSecondary))
          : Wrap(spacing: 2, runSpacing: 2, children: actions),
    ];
  }
}

class _ActivityStat extends StatelessWidget {
  const _ActivityStat({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: 150,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$value',
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: palette.textSecondary, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

class _ActivityList extends StatelessWidget {
  const _ActivityList({
    required this.title,
    required this.entries,
    required this.palette,
  });

  final String title;
  final List<String> entries;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          if (entries.isEmpty)
            Text(
              'Sin registros.',
              style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final entry in entries)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: palette.border),
                    ),
                    child: Text(
                      entry,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _PasswordResetDialog extends StatefulWidget {
  const _PasswordResetDialog({required this.accountLabel});

  final String accountLabel;

  @override
  State<_PasswordResetDialog> createState() => _PasswordResetDialogState();
}

class _PasswordResetDialogState extends State<_PasswordResetDialog> {
  final _password = TextEditingController();
  String _mode = 'GENERATED';
  bool _mustChange = true;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (_mode == 'MANUAL') {
      if (_password.text.trim().isEmpty) {
        setState(() => _error = 'Escribe la contraseña nueva.');
        return;
      }
      if (_password.text.length < 12) {
        setState(() {
          _error = 'La contraseña nueva debe tener al menos 12 caracteres.';
        });
        return;
      }
    }
    Navigator.of(context).pop(
      _PasswordResetInput(
        mode: _mode,
        password: _mode == 'MANUAL' ? _password.text : null,
        mustChangePassword: _mustChange,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return AlertDialog(
      backgroundColor: palette.surface,
      title: Text(
        'Restablecer contraseña',
        style: TextStyle(
          color: palette.textPrimary,
          fontWeight: FontWeight.w800,
        ),
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.accountLabel,
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 14),
              AdminField(
                label: 'Modo',
                child: AdminDropdown<String>(
                  value: _mode,
                  items: const [
                    DropdownMenuItem(
                      value: 'GENERATED',
                      child: Text('Generar contraseña de un solo uso'),
                    ),
                    DropdownMenuItem(
                      value: 'MANUAL',
                      child: Text('Escribir contraseña manual'),
                    ),
                  ],
                  onChanged: (value) => setState(() {
                    _mode = value;
                    _error = null;
                  }),
                ),
              ),
              const SizedBox(height: 12),
              if (_mode == 'GENERATED')
                Text(
                  'Se generará una contraseña aleatoria de 20 caracteres y se mostrará una sola vez. No se guarda en claro ni se envía por correo.',
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                )
              else
                AdminField(
                  label: 'Contraseña nueva',
                  child: AdminInput(
                    controller: _password,
                    hint: 'Mínimo 12 caracteres',
                    icon: Icons.lock_reset_outlined,
                    obscureText: true,
                    keyboardType: TextInputType.visiblePassword,
                  ),
                ),
              const SizedBox(height: 12),
              AdminCheckbox(
                value: _mustChange,
                onChanged: (value) => setState(() => _mustChange = value),
                label: 'Debe cambiar la contraseña en el próximo inicio de sesión',
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                AdminBanner(message: _error!),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Restablecer'),
        ),
      ],
    );
  }
}
