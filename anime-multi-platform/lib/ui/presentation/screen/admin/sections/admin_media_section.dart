import 'package:material_ui/material_ui.dart';

import 'admin_media_form_view.dart';
import 'admin_media_list_view.dart';
import 'admin_media_manage_view.dart';

enum _MediaView { list, form, manage }

/// Sección de medios: listado, ficha y gestor de contenido.
class AdminMediaSection extends StatefulWidget {
  const AdminMediaSection({super.key, this.startWithCreate = false});

  final bool startWithCreate;

  @override
  State<AdminMediaSection> createState() => _AdminMediaSectionState();
}

class _AdminMediaSectionState extends State<AdminMediaSection> {
  late _MediaView _view;
  int? _mediaId;

  @override
  void initState() {
    super.initState();
    _view = widget.startWithCreate ? _MediaView.form : _MediaView.list;
  }

  void _openNew() {
    setState(() {
      _view = _MediaView.form;
      _mediaId = null;
    });
  }

  void _openEdit(int id) {
    setState(() {
      _view = _MediaView.form;
      _mediaId = id;
    });
  }

  void _openManage(int id) {
    setState(() {
      _view = _MediaView.manage;
      _mediaId = id;
    });
  }

  void _backToList() {
    setState(() {
      _view = _MediaView.list;
      _mediaId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    switch (_view) {
      case _MediaView.list:
        return AdminMediaListView(
          key: const ValueKey('admin-media-list'),
          onNew: _openNew,
          onEdit: _openEdit,
          onManage: _openManage,
        );
      case _MediaView.form:
        return AdminMediaFormView(
          key: ValueKey('admin-media-form-${_mediaId ?? 'new'}'),
          mediaId: _mediaId,
          onBack: _backToList,
          onOpenManage: _openManage,
        );
      case _MediaView.manage:
        return AdminMediaManageView(
          key: ValueKey('admin-media-manage-$_mediaId'),
          mediaId: _mediaId!,
          onBack: _backToList,
          onEdit: () => _openEdit(_mediaId!),
        );
    }
  }
}
