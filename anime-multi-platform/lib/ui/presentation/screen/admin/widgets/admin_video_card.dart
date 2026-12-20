import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/core/config/app_config.dart';
import 'package:anime_multi_platform/core/utils/error_messages.dart';
import 'package:anime_multi_platform/ui/data/models/admin/admin_models.dart';
import 'package:anime_multi_platform/ui/data/repositories/admin/admin_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'admin_widgets.dart';

/// Tarjeta de una fuente de vídeo con sus subtítulos y acciones de gestión.
class AdminVideoCard extends StatefulWidget {
  const AdminVideoCard({
    super.key,
    required this.video,
    required this.onChanged,
    this.showDelete = true,
  });

  final AdminVideoSource video;
  final VoidCallback onChanged;
  final bool showDelete;

  @override
  State<AdminVideoCard> createState() => _AdminVideoCardState();
}

class _AdminVideoCardState extends State<AdminVideoCard> {
  final _languageCode = TextEditingController(text: 'es');
  final _label = TextEditingController(text: 'Español');
  bool _defaultSubtitle = false;
  bool _formOpen = false;
  PickedFileData? _subtitleFile;

  bool _uploading = false;
  bool _deleting = false;
  int? _deletingSubtitleId;
  String? _message;
  String? _error;

  @override
  void dispose() {
    _languageCode.dispose();
    _label.dispose();
    super.dispose();
  }

  Future<void> _pickSubtitleFile() async {
    try {
      final file = await pickAdminFile(
        label: 'Subtítulos',
        extensions: const ['vtt', 'srt', 'ass', 'ssa'],
      );
      if (!mounted || file == null) {
        return;
      }
      setState(() {
        _subtitleFile = file;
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

  Future<void> _uploadSubtitle() async {
    if (_uploading) {
      return;
    }
    final file = _subtitleFile;
    setState(() {
      _message = null;
      _error = null;
      if (file == null) {
        _error = 'Selecciona un archivo de subtítulos.';
      } else if (_languageCode.text.trim().isEmpty) {
        _error = 'Indica el código de idioma.';
      }
    });
    if (file == null || _languageCode.text.trim().isEmpty) {
      return;
    }
    setState(() => _uploading = true);
    try {
      await context.read<AdminRepository>().uploadSubtitle(
        widget.video.id,
        bytes: file.bytes,
        filename: file.name,
        languageCode: _languageCode.text.trim(),
        label: cleanAdminText(_label.text),
        defaultSubtitle: _defaultSubtitle,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _uploading = false;
        _subtitleFile = null;
        _message = 'Subtítulo añadido.';
      });
      widget.onChanged();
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

  Future<void> _deleteSubtitle(AdminSubtitle subtitle) async {
    final name = subtitle.label.trim().isEmpty
        ? subtitle.languageCode
        : subtitle.label;
    final confirmed = await showAdminConfirm(
      context,
      title: 'Eliminar subtítulo',
      message: '¿Eliminar el subtítulo «$name»?',
    );
    if (!confirmed || !mounted) {
      return;
    }
    setState(() {
      _message = null;
      _error = null;
      _deletingSubtitleId = subtitle.id;
    });
    try {
      await context.read<AdminRepository>().deleteSubtitle(subtitle.id);
      if (!mounted) {
        return;
      }
      setState(() {
        _deletingSubtitleId = null;
        _message = 'Subtítulo eliminado.';
      });
      widget.onChanged();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _deletingSubtitleId = null;
        _error = messageFromError(error);
      });
    }
  }

  Future<void> _deleteVideo() async {
    final confirmed = await showAdminConfirm(
      context,
      title: 'Eliminar fuente de vídeo',
      message: '¿Eliminar esta fuente de vídeo y sus subtítulos?',
    );
    if (!confirmed || !mounted) {
      return;
    }
    setState(() {
      _message = null;
      _error = null;
      _deleting = true;
    });
    try {
      await context.read<AdminRepository>().deleteVideo(widget.video.id);
      if (!mounted) {
        return;
      }
      widget.onChanged();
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
    final video = widget.video;
    final streamUrl = context.read<AppConfig>().resolveUrl(video.streamUrl);
    final message = _message ?? _error;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  Text(
                    video.label.trim().isEmpty
                        ? 'Fuente de vídeo'
                        : video.label,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
                  ),
                  AdminBadge(
                    text: video.sourceType == 'LOCAL' ? 'Local' : 'URL',
                    outlined: true,
                  ),
                  if (video.quality?.trim().isNotEmpty == true)
                    AdminBadge(text: video.quality!),
                  if (video.audioLanguage?.trim().isNotEmpty == true)
                    AdminBadge(text: 'Audio: ${video.audioLanguage}'),
                  if (video.primary) const AdminBadge(text: 'Principal'),
                ],
              ),
              if (widget.showDelete)
                AdminLinkButton(
                  label: _deleting ? 'Eliminando…' : 'Eliminar',
                  danger: true,
                  onPressed: _deleting ? null : _deleteVideo,
                ),
            ],
          ),
          const SizedBox(height: 8),
          SelectableText(
            streamUrl?.toString() ?? video.streamUrl ?? '—',
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 12,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _Meta(text: formatAdminBytes(video.sizeBytes)),
              if (video.durationSeconds != null)
                _Meta(text: formatAdminDuration(video.durationSeconds)),
              if (video.mimeType?.trim().isNotEmpty == true)
                _Meta(text: video.mimeType!),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                'Subtítulos',
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (video.subtitles.isEmpty)
                Text(
                  'Ninguno todavía',
                  style: TextStyle(color: palette.textSecondary, fontSize: 12),
                )
              else
                for (final subtitle in video.subtitles)
                  Container(
                    padding: const EdgeInsets.fromLTRB(8, 3, 2, 3),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: palette.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${subtitle.languageCode} · ${subtitle.format}',
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 2),
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: _deletingSubtitleId == subtitle.id
                              ? null
                              : () => _deleteSubtitle(subtitle),
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: Icon(
                              Icons.close,
                              size: 14,
                              color: palette.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              AdminLinkButton(
                label: _formOpen ? 'Ocultar formulario' : '+ Añadir subtítulo',
                onPressed: () => setState(() {
                  _formOpen = !_formOpen;
                  _message = null;
                  _error = null;
                }),
              ),
            ],
          ),
          if (_formOpen) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: palette.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.end,
                    children: [
                      SizedBox(
                        width: 200,
                        child: AdminField(
                          label: 'Código de idioma *',
                          child: AdminInput(
                            controller: _languageCode,
                            hint: 'es, en…',
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 200,
                        child: AdminField(
                          label: 'Etiqueta',
                          child: AdminInput(
                            controller: _label,
                            hint: 'Español',
                          ),
                        ),
                      ),
                      AdminCheckbox(
                        value: _defaultSubtitle,
                        onChanged: (value) =>
                            setState(() => _defaultSubtitle = value),
                        label: 'Predeterminado',
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      AdminButton(
                        label: _subtitleFile?.name ?? 'Elegir archivo',
                        icon: Icons.attach_file,
                        secondary: true,
                        small: true,
                        onPressed: _uploading ? null : _pickSubtitleFile,
                      ),
                      AdminButton(
                        label: _uploading ? 'Subiendo…' : 'Subir subtítulo',
                        icon: Icons.upload_file_outlined,
                        small: true,
                        busy: _uploading,
                        onPressed: _subtitleFile == null
                            ? null
                            : _uploadSubtitle,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          if (message != null) ...[
            const SizedBox(height: 8),
            Text(
              message,
              style: TextStyle(
                color: _error != null
                    ? const Color(0xFFFF6B63)
                    : const Color(0xFF4CAF50),
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(color: context.palette.textSecondary, fontSize: 12),
    );
  }
}

/// Formularios para añadir una fuente por URL o subir un archivo de vídeo.
class AdminVideoCreator extends StatefulWidget {
  const AdminVideoCreator({
    super.key,
    required this.onChanged,
    this.mediaId,
    this.episodeId,
  }) : assert((mediaId == null) != (episodeId == null));

  final int? mediaId;
  final int? episodeId;
  final VoidCallback onChanged;

  @override
  State<AdminVideoCreator> createState() => _AdminVideoCreatorState();
}

class _AdminVideoCreatorState extends State<AdminVideoCreator> {
  // URL
  final _url = TextEditingController();
  final _label = TextEditingController();
  final _quality = TextEditingController();
  final _audioLanguage = TextEditingController();
  bool _primary = false;
  bool _saving = false;

  // Archivo
  PickedFileData? _file;
  final _uploadLabel = TextEditingController();
  final _uploadQuality = TextEditingController();
  final _uploadAudio = TextEditingController();
  bool _uploadPrimary = false;
  bool _overwrite = false;
  bool _uploading = false;

  String? _message;
  String? _error;

  @override
  void dispose() {
    _url.dispose();
    _label.dispose();
    _quality.dispose();
    _audioLanguage.dispose();
    _uploadLabel.dispose();
    _uploadQuality.dispose();
    _uploadAudio.dispose();
    super.dispose();
  }

  Future<void> _addByUrl() async {
    if (_saving) {
      return;
    }
    final url = _url.text.trim();
    if (url.isEmpty) {
      setState(() {
        _message = null;
        _error = 'La URL del vídeo es obligatoria.';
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
      'sourceType': 'URL',
      'url': url,
      if (cleanAdminText(_label.text) != null)
        'label': cleanAdminText(_label.text),
      if (cleanAdminText(_quality.text) != null)
        'quality': cleanAdminText(_quality.text),
      if (cleanAdminText(_audioLanguage.text) != null)
        'audioLanguage': cleanAdminText(_audioLanguage.text),
      'primary': _primary,
    };
    try {
      if (widget.mediaId != null) {
        await repo.createVideoForMedia(widget.mediaId!, body);
      } else {
        await repo.createVideoForEpisode(widget.episodeId!, body);
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _url.clear();
        _label.clear();
        _quality.clear();
        _audioLanguage.clear();
        _primary = false;
        _message = 'Fuente de vídeo añadida.';
      });
      widget.onChanged();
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

  Future<void> _pickVideoFile() async {
    try {
      final file = await pickAdminFile(
        label: 'Vídeo',
        extensions: const ['mp4', 'webm', 'mkv', 'm4v', 'mov', 'ogv'],
      );
      if (!mounted || file == null) {
        return;
      }
      setState(() {
        _file = file;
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
    final file = _file;
    if (file == null) {
      setState(() {
        _message = null;
        _error = 'Selecciona un archivo de vídeo.';
      });
      return;
    }
    setState(() {
      _uploading = true;
      _message = null;
      _error = null;
    });
    final repo = context.read<AdminRepository>();
    try {
      if (widget.mediaId != null) {
        await repo.uploadVideoForMedia(
          widget.mediaId!,
          bytes: file.bytes,
          filename: file.name,
          label: cleanAdminText(_uploadLabel.text),
          quality: cleanAdminText(_uploadQuality.text),
          audioLanguage: cleanAdminText(_uploadAudio.text),
          primary: _uploadPrimary,
          overwrite: _overwrite,
        );
      } else {
        await repo.uploadVideoForEpisode(
          widget.episodeId!,
          bytes: file.bytes,
          filename: file.name,
          label: cleanAdminText(_uploadLabel.text),
          quality: cleanAdminText(_uploadQuality.text),
          audioLanguage: cleanAdminText(_uploadAudio.text),
          primary: _uploadPrimary,
          overwrite: _overwrite,
        );
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _uploading = false;
        _file = null;
        _message = 'Archivo subido y registrado correctamente.';
      });
      widget.onChanged();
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

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final urlCard = _SubCard(
      title: 'Añadir fuente por URL',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AdminField(
            label: 'URL *',
            child: AdminInput(
              controller: _url,
              hint: '/api/media/files/... o https://...',
              urlMode: true,
              icon: Icons.link_outlined,
              onSubmitted: (_) => _addByUrl(),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              SizedBox(
                width: 180,
                child: AdminField(
                  label: 'Etiqueta',
                  child: AdminInput(controller: _label, hint: '1080p'),
                ),
              ),
              SizedBox(
                width: 140,
                child: AdminField(
                  label: 'Calidad',
                  child: AdminInput(controller: _quality, hint: '1080p'),
                ),
              ),
              SizedBox(
                width: 140,
                child: AdminField(
                  label: 'Idioma de audio',
                  child: AdminInput(controller: _audioLanguage, hint: 'es'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          AdminCheckbox(
            value: _primary,
            onChanged: (value) => setState(() => _primary = value),
            label: 'Principal',
          ),
          const SizedBox(height: 10),
          AdminButton(
            label: 'Añadir fuente',
            icon: Icons.add_link,
            busy: _saving,
            small: true,
            onPressed: _addByUrl,
          ),
        ],
      ),
    );

    final uploadCard = _SubCard(
      title: 'Subir archivo de vídeo',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AdminField(
            label: 'Archivo',
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: palette.border),
              ),
              child: Text(
                _file?.name ?? 'Ningún archivo seleccionado',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _file == null
                      ? palette.textSecondary
                      : palette.textPrimary,
                  fontSize: 13,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          AdminButton(
            label: 'Elegir vídeo',
            icon: Icons.attach_file,
            secondary: true,
            small: true,
            onPressed: _uploading ? null : _pickVideoFile,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              SizedBox(
                width: 180,
                child: AdminField(
                  label: 'Etiqueta',
                  child: AdminInput(controller: _uploadLabel),
                ),
              ),
              SizedBox(
                width: 140,
                child: AdminField(
                  label: 'Calidad',
                  child: AdminInput(controller: _uploadQuality, hint: '1080p'),
                ),
              ),
              SizedBox(
                width: 140,
                child: AdminField(
                  label: 'Idioma de audio',
                  child: AdminInput(controller: _uploadAudio, hint: 'es'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            children: [
              AdminCheckbox(
                value: _uploadPrimary,
                onChanged: (value) => setState(() => _uploadPrimary = value),
                label: 'Principal',
              ),
              AdminCheckbox(
                value: _overwrite,
                onChanged: (value) => setState(() => _overwrite = value),
                label: 'Sobrescribir si existe',
              ),
            ],
          ),
          const SizedBox(height: 10),
          AdminButton(
            label: 'Subir vídeo',
            icon: Icons.upload_file_outlined,
            busy: _uploading,
            small: true,
            onPressed: _file == null ? null : _upload,
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_message != null) AdminBanner(message: _message!, isError: false),
        if (_error != null) AdminBanner(message: _error!),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 780) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: urlCard),
                  const SizedBox(width: 14),
                  Expanded(child: uploadCard),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [urlCard, const SizedBox(height: 14), uploadCard],
            );
          },
        ),
      ],
    );
  }
}

class _SubCard extends StatelessWidget {
  const _SubCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
