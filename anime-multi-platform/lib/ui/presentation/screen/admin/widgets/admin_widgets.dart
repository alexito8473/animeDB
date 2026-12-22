import 'dart:math' as math;
import 'dart:typed_data';

import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/shared/widgets/app_checkbox_tile.dart';
import 'package:anime_multi_platform/shared/widgets/app_focus_ring.dart';
import 'package:anime_multi_platform/shared/widgets/poster_image.dart';
import 'package:anime_multi_platform/shared/widgets/remote_aware_text_field.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../../widgets/auth/auth_form_scaffold.dart';

/// Archivo elegido por el usuario junto a su contenido en memoria.
class PickedFileData {
  const PickedFileData({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}

/// Abre el selector nativo de archivos. Devuelve `null` si se cancela.
Future<PickedFileData?> pickAdminFile({
  required String label,
  List<String>? extensions,
}) async {
  final file = await openFile(
    acceptedTypeGroups: [XTypeGroup(label: label, extensions: extensions)],
  );
  if (file == null) {
    return null;
  }
  final bytes = await file.readAsBytes();
  return PickedFileData(name: file.name, bytes: bytes);
}

/// Diálogo de confirmación para acciones destructivas.
Future<bool> showAdminConfirm(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Eliminar',
  bool danger = true,
}) async {
  final palette = context.palette;
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: palette.surface,
      title: Text(
        title,
        style: TextStyle(
          color: palette.textPrimary,
          fontWeight: FontWeight.w800,
        ),
      ),
      content: Text(
        message,
        style: TextStyle(color: palette.textSecondary, height: 1.4),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: danger ? const Color(0xFFD32F2F) : palette.accent,
          ),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Casilla con etiqueta clicable y compatible con mando.
class AdminCheckbox extends StatelessWidget {
  const AdminCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    return AppCheckboxTile(
      value: value,
      onChanged: onChanged,
      label: label,
    );
  }
}

// ---------------------------------------------------------------
// Etiquetas y formato
// ---------------------------------------------------------------

String adminMediaCategoryLabel(String value) {
  return switch (value) {
    'ANIME' => 'Anime',
    'CARTOON' => 'Caricatura',
    'LIVE_ACTION' => 'Acción real',
    'OTHER' => 'Otros',
    _ => value,
  };
}

String adminMediaFormatLabel(String value) {
  return switch (value) {
    'SERIES' => 'Serie',
    'MOVIE' => 'Película',
    'OVA' => 'OVA',
    'ONA' => 'ONA',
    'SPECIAL' => 'Especial',
    'SHORT' => 'Corto',
    _ => value,
  };
}

String adminMediaStatusLabel(String value) {
  return switch (value) {
    'ONGOING' => 'En emisión',
    'FINISHED' => 'Finalizado',
    'UPCOMING' => 'Próximamente',
    'CANCELLED' => 'Cancelado',
    _ => value,
  };
}

String adminEpisodeStatusLabel(String value) {
  return switch (value) {
    'ACTIVE' => 'Activo',
    'INACTIVE' => 'Inactivo',
    'UPCOMING' => 'Próximamente',
    _ => value,
  };
}

String adminAuditActionLabel(String action) {
  return switch (action) {
    'LOGIN_SUCCESS' => 'Inicio de sesión',
    'LOGIN_FAILED' => 'Intento fallido',
    'LOGIN_LOCKED' => 'Cuenta bloqueada',
    'LOGIN_RATE_LIMITED' => 'Límite de acceso',
    'LOGOUT' => 'Cierre de sesión',
    'PASSWORD_CHANGED' => 'Contraseña cambiada',
    'PASSWORD_RESET_REQUESTED' => 'Reset solicitado',
    'PASSWORD_RESET_RATE_LIMITED' => 'Límite de reset',
    'PASSWORD_RESET_COMPLETED' => 'Reset completado',
    'ADMIN_CREATED' => 'Administrador creado',
    'ADMIN_UPDATED' => 'Administrador editado',
    'ADMIN_ACTIVATED' => 'Administrador activado',
    'ADMIN_DEACTIVATED' => 'Administrador desactivado',
    'ADMIN_ROLE_CHANGED' => 'Rol cambiado',
    'ADMIN_PASSWORD_RESET' => 'Contraseña restablecida',
    'SUPER_ADMIN_CREATED' => 'Superadministrador creado',
    'SUPER_ADMIN_RECOVERED' => 'Superadministrador recuperado',
    'PRIMARY_TOKEN_CREATED' => 'Token del principal creado',
    'PRIMARY_REGISTERED' => 'Administrador principal registrado',
    'PRIMARY_REGISTRATION_REJECTED' => 'Autorregistro rechazado',
    'ACCOUNT_UPDATED' => 'Cuenta actualizada',
    'ACCOUNT_SUSPENDED' => 'Cuenta suspendida',
    'ACCOUNT_REACTIVATED' => 'Cuenta reactivada',
    'ACCOUNT_DELETED' => 'Cuenta eliminada',
    'ACCOUNT_PASSWORD_RESET' => 'Contraseña de cuenta restablecida',
    'ACCOUNT_FORCE_PASSWORD_CHANGE' => 'Cambio obligatorio de contraseña',
    'ACCOUNT_SESSIONS_REVOKED' => 'Sesiones de cuenta revocadas',
    _ => action,
  };
}

const adminAuditActions = <String>[
  'LOGIN_SUCCESS',
  'LOGIN_FAILED',
  'LOGIN_LOCKED',
  'LOGIN_RATE_LIMITED',
  'LOGOUT',
  'PASSWORD_CHANGED',
  'PASSWORD_RESET_REQUESTED',
  'PASSWORD_RESET_RATE_LIMITED',
  'PASSWORD_RESET_COMPLETED',
  'ADMIN_CREATED',
  'ADMIN_UPDATED',
  'ADMIN_ACTIVATED',
  'ADMIN_DEACTIVATED',
  'ADMIN_ROLE_CHANGED',
  'ADMIN_PASSWORD_RESET',
  'SUPER_ADMIN_CREATED',
  'SUPER_ADMIN_RECOVERED',
  'PRIMARY_TOKEN_CREATED',
  'PRIMARY_REGISTERED',
  'PRIMARY_REGISTRATION_REJECTED',
  'ACCOUNT_UPDATED',
  'ACCOUNT_SUSPENDED',
  'ACCOUNT_REACTIVATED',
  'ACCOUNT_DELETED',
  'ACCOUNT_PASSWORD_RESET',
  'ACCOUNT_FORCE_PASSWORD_CHANGE',
  'ACCOUNT_SESSIONS_REVOKED',
];

String _two(int value) => value.toString().padLeft(2, '0');

String formatAdminDateTime(DateTime? value) {
  if (value == null) {
    return '—';
  }
  final local = value.toLocal();
  return '${_two(local.day)}/${_two(local.month)}/${local.year} '
      '${_two(local.hour)}:${_two(local.minute)}';
}

String formatAdminBytes(int? bytes) {
  if (bytes == null || bytes <= 0) {
    return '—';
  }
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var index = 0;
  while (value >= 1024 && index < units.length - 1) {
    value /= 1024;
    index++;
  }
  return '${value.toStringAsFixed(index == 0 ? 0 : 1)} ${units[index]}';
}

String formatAdminDuration(int? seconds) {
  if (seconds == null || seconds <= 0) {
    return '—';
  }
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  final remaining = seconds % 60;
  if (hours > 0) {
    return '$hours:${_two(minutes)}:${_two(remaining)}';
  }
  return '$minutes:${_two(remaining)}';
}

String? cleanAdminText(String? value) {
  final trimmed = value?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

int? parseIntOrNull(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) {
    return null;
  }
  return int.tryParse(trimmed);
}

// ---------------------------------------------------------------
// Componentes visuales
// ---------------------------------------------------------------

/// Tarjeta base del panel de administración.
class AdminCard extends StatelessWidget {
  const AdminCard({
    super.key,
    required this.child,
    this.title,
    this.subtitle,
    this.trailing,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final String? title;
  final String? subtitle;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: padding,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null || trailing != null) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (title != null)
                        Text(
                          title!,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle!,
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 13,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 12), trailing!],
              ],
            ),
            const SizedBox(height: 14),
          ],
          child,
        ],
      ),
    );
  }
}

/// Cabecera de una sección del panel.
class AdminSectionHeader extends StatelessWidget {
  const AdminSectionHeader({
    super.key,
    required this.title,
    required this.description,
    this.actions = const [],
  });

  final String title;
  final String description;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 12,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ANIMEDB / ADMIN',
                  style: TextStyle(
                    color: palette.accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  description,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 13.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          if (actions.isNotEmpty)
            Wrap(spacing: 8, runSpacing: 8, children: actions),
        ],
      ),
    );
  }
}

/// Aviso de éxito o error dentro de una sección.
class AdminBanner extends StatelessWidget {
  const AdminBanner({super.key, required this.message, this.isError = true});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? const Color(0xFFFF6B63) : const Color(0xFF4CAF50);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.check_circle_outline,
            color: color,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SelectableText(
              message,
              style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Etiqueta con un campo y su control.
class AdminField extends StatelessWidget {
  const AdminField({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text(
            label,
            style: TextStyle(
              color: context.palette.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Campo de texto compatible con mando y teclado.
class AdminInput extends StatelessWidget {
  const AdminInput({
    super.key,
    required this.controller,
    this.hint,
    this.icon,
    this.keyboardType,
    this.obscureText = false,
    this.enabled = true,
    this.onChanged,
    this.onSubmitted,
    this.urlMode = false,
    this.autofocus = false,
    this.maxLines = 1,
  });

  final TextEditingController controller;
  final String? hint;
  final IconData? icon;
  final TextInputType? keyboardType;
  final bool obscureText;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool urlMode;
  final bool autofocus;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    return RemoteAwareTextField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      enabled: enabled,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      urlMode: urlMode,
      autofocus: autofocus,
      maxLines: maxLines,
      decoration: authInputDecoration(context, hintText: hint, icon: icon),
    );
  }
}

/// Desplegable estilizado para formularios del panel.
class AdminDropdown<T> extends StatelessWidget {
  const AdminDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.enabled = true,
  });

  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<T>(
      initialValue: value,
      isExpanded: true,
      decoration: authInputDecoration(context),
      dropdownColor: context.palette.surfaceElevated,
      style: TextStyle(color: context.palette.textPrimary, fontSize: 14),
      iconEnabledColor: context.palette.textSecondary,
      items: items,
      onChanged: enabled
          ? (next) {
              if (next != null) {
                onChanged(next);
              }
            }
          : null,
    );
  }
}

/// Botón principal o secundario con estado de carga.
class AdminButton extends StatelessWidget {
  const AdminButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.secondary = false,
    this.danger = false,
    this.busy = false,
    this.small = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool secondary;
  final bool danger;
  final bool busy;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final foreground = danger
        ? const Color(0xFFFF6B63)
        : secondary
        ? palette.textPrimary
        : Colors.white;
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (busy)
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: foreground),
          )
        else if (icon != null)
          Icon(icon, size: small ? 16 : 18),
        if (busy || icon != null) const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            fontSize: small ? 13 : 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
    final height = small ? 38.0 : 46.0;
    final padding = EdgeInsets.symmetric(horizontal: small ? 12 : 16);

    if (secondary || danger) {
      return SizedBox(
        height: height,
        child: OutlinedButton(
          onPressed: busy ? null : onPressed,
          style: OutlinedButton.styleFrom(
            foregroundColor: foreground,
            padding: padding,
            side: BorderSide(
              color: danger ? const Color(0x80FF6B63) : palette.border,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: child,
        ),
      );
    }

    return SizedBox(
      height: height,
      child: FilledButton(
        onPressed: busy ? null : onPressed,
        style: FilledButton.styleFrom(
          padding: padding,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: child,
      ),
    );
  }
}

/// Enlace de acción compacto dentro de tablas y listas.
class AdminLinkButton extends StatelessWidget {
  const AdminLinkButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.danger = false,
    this.muted = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool danger;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = danger
        ? const Color(0xFFFF6B63)
        : muted
        ? palette.textSecondary
        : palette.accent;
    return AppFocusRing(
      borderRadius: BorderRadius.circular(8),
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: color,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          minimumSize: const Size(0, 34),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// Etiqueta de estado o tipo.
class AdminBadge extends StatelessWidget {
  const AdminBadge({
    super.key,
    required this.text,
    this.color,
    this.outlined = false,
  });

  final String text;
  final Color? color;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final effective = color ?? palette.accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: outlined ? null : effective.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(7),
        border: outlined ? Border.all(color: palette.border) : null,
      ),
      child: Text(
        text,
        style: TextStyle(
          color: outlined ? palette.textSecondary : effective,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Estado vacío reutilizable.
class AdminEmptyState extends StatelessWidget {
  const AdminEmptyState({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.action,
  });

  final String title;
  final String message;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 12),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 42, color: palette.textSecondary),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            if (action != null) ...[const SizedBox(height: 14), action!],
          ],
        ),
      ),
    );
  }
}

/// Indicador de carga compacto para secciones.
class AdminLoading extends StatelessWidget {
  const AdminLoading({super.key, this.message = 'Cargando...'});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 26),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: context.palette.accent,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              message,
              style: TextStyle(
                color: context.palette.textSecondary,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rejilla adaptable de dos columnas.
class AdminFormGrid extends StatelessWidget {
  const AdminFormGrid({super.key, required this.children, this.spacing = 14});

  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 720 ? 2 : 1;
        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}

/// Columna de tabla del panel.
class AdminTableColumn {
  const AdminTableColumn(this.label, {this.flex = 1, this.width});

  final String label;
  final int flex;
  final double? width;
}

/// Tabla con desplazamiento horizontal en pantallas estrechas.
class AdminDataTable extends StatelessWidget {
  const AdminDataTable({
    super.key,
    required this.columns,
    required this.rows,
    this.minWidth = 760,
  });

  final List<AdminTableColumn> columns;
  final List<List<Widget>> rows;
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.max(constraints.maxWidth, minWidth);
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surfaceElevated,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      for (final column in columns)
                        _cell(
                          column,
                          Text(
                            column.label.toUpperCase(),
                            style: TextStyle(
                              color: palette.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                for (var index = 0; index < rows.length; index++) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: palette.border.withValues(alpha: 0.6),
                        ),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        for (var i = 0; i < columns.length; i++)
                          _cell(
                            columns[i],
                            i < rows[index].length
                                ? rows[index][i]
                                : const SizedBox.shrink(),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _cell(AdminTableColumn column, Widget child) {
    final padded = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: child,
    );
    if (column.width != null) {
      return SizedBox(width: column.width, child: padded);
    }
    return Expanded(flex: column.flex, child: padded);
  }
}

/// Pie de paginación reutilizable.
class AdminPagination extends StatelessWidget {
  const AdminPagination({
    super.key,
    required this.page,
    required this.totalPages,
    required this.totalElements,
    required this.onPage,
    this.itemLabel = 'elemento(s)',
  });

  final int page;
  final int totalPages;
  final int totalElements;
  final ValueChanged<int> onPage;
  final String itemLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final pages = totalPages < 1 ? 1 : totalPages;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          Text(
            '$totalElements $itemLabel',
            style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
          ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              AdminButton(
                label: 'Anterior',
                icon: Icons.chevron_left,
                secondary: true,
                small: true,
                onPressed: page > 0 ? () => onPage(page - 1) : null,
              ),
              Text(
                'Página ${page + 1} de $pages',
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              AdminButton(
                label: 'Siguiente',
                icon: Icons.chevron_right,
                secondary: true,
                small: true,
                onPressed: page + 1 < totalPages
                    ? () => onPage(page + 1)
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Miniatura cuadrada para tablas de administración.
class AdminThumb extends StatelessWidget {
  const AdminThumb({
    super.key,
    required this.url,
    this.width = 46,
    this.height = 64,
    this.placeholderIcon = Icons.movie_outlined,
  });

  final Uri? url;
  final double width;
  final double height;
  final IconData placeholderIcon;

  @override
  Widget build(BuildContext context) {
    if (url == null) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: context.palette.surfaceElevated,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          placeholderIcon,
          size: 20,
          color: context.palette.textSecondary,
        ),
      );
    }
    return PosterImage(
      url: url,
      width: width,
      height: height,
      borderRadius: BorderRadius.circular(8),
    );
  }
}
