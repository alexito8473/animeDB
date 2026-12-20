import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/core/utils/error_messages.dart';
import 'package:anime_multi_platform/ui/data/models/admin/admin_models.dart';
import 'package:anime_multi_platform/ui/data/repositories/admin/admin_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../widgets/admin_widgets.dart';

/// Explorador y gestor de la carpeta de medios del servidor.
class AdminStorageSection extends StatefulWidget {
  const AdminStorageSection({super.key});

  @override
  State<AdminStorageSection> createState() => _AdminStorageSectionState();
}

class _AdminStorageSectionState extends State<AdminStorageSection> {
  final _folderName = TextEditingController();

  String _path = '';
  List<AdminStorageEntry> _entries = const [];
  bool _loaded = false;
  bool _loading = true;
  bool _loadError = false;
  bool _creating = false;
  bool _uploading = false;
  bool _overwrite = false;
  PickedFileData? _uploadFile;
  String? _message;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      _load('');
    }
  }

  @override
  void dispose() {
    _folderName.dispose();
    super.dispose();
  }

  Future<void> _load(String path) async {
    final repo = context.read<AdminRepository>();
    setState(() {
      _loading = true;
      _loadError = false;
    });
    try {
      final entries = await repo.storageEntries(path: path);
      if (!mounted) {
        return;
      }
      setState(() {
        _path = path;
        _entries = entries;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loadError = true;
        _loading = false;
        _error = messageFromError(error);
      });
    }
  }

  List<({String label, String path})> get _breadcrumbs {
    final crumbs = <({String label, String path})>[(label: 'Medios', path: '')];
    if (_path.isEmpty) {
      return crumbs;
    }
    var current = '';
    for (final part in _path.split('/').where((item) => item.isNotEmpty)) {
      current = current.isEmpty ? part : '$current/$part';
      crumbs.add((label: part, path: current));
    }
    return crumbs;
  }

  Future<void> _createFolder() async {
    if (_creating) {
      return;
    }
    final name = _folderName.text.trim().replaceAll(RegExp(r'[\\/]+'), '-');
    if (name.isEmpty) {
      setState(() {
        _message = null;
        _error = 'Escribe un nombre para la carpeta.';
      });
      return;
    }
    final target = _path.isEmpty ? name : '$_path/$name';
    setState(() {
      _creating = true;
      _message = null;
      _error = null;
    });
    try {
      await context.read<AdminRepository>().createFolder(target);
      if (!mounted) {
        return;
      }
      setState(() {
        _creating = false;
        _folderName.clear();
        _message = 'Carpeta creada.';
      });
      await _load(_path);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _creating = false;
        _error = messageFromError(error);
      });
    }
  }

  Future<void> _pickUploadFile() async {
    try {
      final file = await pickAdminFile(
        label: 'Vídeo o subtítulo',
        extensions: const [
          'mp4',
          'webm',
          'mkv',
          'm4v',
          'mov',
          'ogv',
          'vtt',
          'srt',
          'ass',
          'ssa',
        ],
      );
      if (!mounted || file == null) {
        return;
      }
      setState(() {
        _uploadFile = file;
        _message = null;
        _error = null;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _error = messageFromError(error));
    }
  }

  Future<void> _upload() async {
    if (_uploading) {
      return;
    }
    final file = _uploadFile;
    if (file == null) {
      setState(() {
        _message = null;
        _error = 'Selecciona un archivo de vídeo o subtítulo.';
      });
      return;
    }
    setState(() {
      _uploading = true;
      _message = null;
      _error = null;
    });
    try {
      await context.read<AdminRepository>().uploadStorageFile(
        path: _path,
        bytes: file.bytes,
        filename: file.name,
        overwrite: _overwrite,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _uploading = false;
        _uploadFile = null;
        _message = 'Archivo subido correctamente.';
      });
      await _load(_path);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _uploading = false;
        _error = messageFromError(error);
      });
    }
  }

  Future<void> _delete(AdminStorageEntry entry) async {
    final suffix = entry.directory ? ' y su contenido' : '';
    final confirmed = await showAdminConfirm(
      context,
      title: 'Eliminar elemento',
      message: '¿Eliminar «${entry.name}»$suffix?',
    );
    if (!confirmed || !mounted) {
      return;
    }
    setState(() {
      _message = null;
      _error = null;
    });
    try {
      await context.read<AdminRepository>().deleteStorageEntry(entry.path);
      if (!mounted) {
        return;
      }
      setState(() => _message = 'Elemento eliminado.');
      await _load(_path);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _error = messageFromError(error));
    }
  }

  String _entryType(AdminStorageEntry entry) {
    if (entry.directory) {
      return 'Carpeta';
    }
    final dot = entry.name.lastIndexOf('.');
    return dot >= 0 ? entry.name.substring(dot + 1).toUpperCase() : 'Archivo';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final crumbs = _breadcrumbs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminSectionHeader(
          title: 'Archivos',
          description: 'Gestor de la carpeta de medios del servidor. Los vídeos subidos aquí deben registrarse después en la ficha o en el episodio correspondiente.',
          actions: [
            AdminButton(
              label: 'Actualizar',
              icon: Icons.refresh,
              secondary: true,
              onPressed: _loading ? null : () => _load(_path),
            ),
          ],
        ),
        if (_message != null) AdminBanner(message: _message!, isError: false),
        if (_error != null) AdminBanner(message: _error!),
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 2,
                runSpacing: 4,
                children: [
                  for (var i = 0; i < crumbs.length; i++) ...[
                    AdminLinkButton(
                      label: crumbs[i].label,
                      muted: i == crumbs.length - 1,
                      onPressed: i == crumbs.length - 1
                          ? null
                          : () => _load(crumbs[i].path),
                    ),
                    if (i < crumbs.length - 1)
                      Text(
                        '/',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              AdminFormGrid(
                spacing: 16,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Nueva carpeta',
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: AdminInput(
                              controller: _folderName,
                              hint: 'Nombre de la nueva carpeta',
                              icon: Icons.create_new_folder_outlined,
                              onSubmitted: (_) => _createFolder(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          AdminButton(
                            label: 'Crear carpeta',
                            icon: Icons.add,
                            secondary: true,
                            busy: _creating,
                            onPressed: _createFolder,
                          ),
                        ],
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Subir archivo',
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: palette.surfaceElevated,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: palette.border),
                        ),
                        child: Text(
                          _uploadFile?.name ?? 'Ningún archivo seleccionado',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _uploadFile == null
                                ? palette.textSecondary
                                : palette.textPrimary,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          AdminButton(
                            label: 'Elegir archivo',
                            icon: Icons.attach_file,
                            secondary: true,
                            small: true,
                            onPressed: _uploading ? null : _pickUploadFile,
                          ),
                          AdminCheckbox(
                            value: _overwrite,
                            onChanged: (value) =>
                                setState(() => _overwrite = value),
                            label: 'Sobrescribir',
                          ),
                          AdminButton(
                            label: 'Subir archivo',
                            icon: Icons.upload_file_outlined,
                            small: true,
                            busy: _uploading,
                            onPressed: _uploadFile == null ? null : _upload,
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text.rich(
                TextSpan(
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12.5,
                  ),
                  children: [
                    const TextSpan(text: 'Ruta actual: '),
                    TextSpan(
                      text: _path.isEmpty ? '/' : '/$_path',
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'monospace',
                      ),
                    ),
                    const TextSpan(
                      text: ' — Se corresponde con la carpeta /srv/anime-platform/media del servidor.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _buildEntries(palette),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEntries(AppPalette palette) {
    if (_loading) {
      return const AdminLoading(message: 'Cargando archivos...');
    }
    if (_loadError) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'No se pudo abrir la carpeta.',
            style: TextStyle(color: palette.textSecondary),
          ),
          const SizedBox(height: 10),
          AdminButton(
            label: 'Reintentar',
            secondary: true,
            small: true,
            onPressed: () => _load(_path),
          ),
        ],
      );
    }
    if (_entries.isEmpty) {
      return const AdminEmptyState(
        icon: Icons.folder_open_outlined,
        title: 'Esta carpeta está vacía',
        message: 'Crea una carpeta o sube un vídeo o subtítulo.',
      );
    }
    return AdminDataTable(
      minWidth: 780,
      columns: const [
        AdminTableColumn('Nombre', flex: 3),
        AdminTableColumn('Tipo', flex: 1),
        AdminTableColumn('Tamaño', flex: 1),
        AdminTableColumn('Modificado', flex: 2),
        AdminTableColumn('', width: 130),
      ],
      rows: [
        for (final entry in _entries)
          [
            Row(
              children: [
                Icon(
                  entry.directory
                      ? Icons.folder_outlined
                      : Icons.insert_drive_file_outlined,
                  size: 19,
                  color: entry.directory
                      ? palette.accent
                      : palette.textSecondary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: entry.directory ? () => _load(entry.path) : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        entry.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontWeight: entry.directory
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Text(
              _entryType(entry),
              style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
            ),
            Text(
              entry.directory ? '—' : formatAdminBytes(entry.size),
              style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
            ),
            Text(
              formatAdminDateTime(entry.modifiedAt),
              style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
            ),
            Wrap(
              spacing: 2,
              children: [
                if (entry.directory)
                  AdminLinkButton(
                    label: 'Abrir',
                    onPressed: () => _load(entry.path),
                  ),
                AdminLinkButton(
                  label: 'Eliminar',
                  danger: true,
                  onPressed: () => _delete(entry),
                ),
              ],
            ),
          ],
      ],
    );
  }
}
