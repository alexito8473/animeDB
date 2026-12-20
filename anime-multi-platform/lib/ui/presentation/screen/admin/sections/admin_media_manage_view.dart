import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/core/config/app_config.dart';
import 'package:anime_multi_platform/core/utils/error_messages.dart';
import 'package:anime_multi_platform/ui/data/models/admin/admin_models.dart';
import 'package:anime_multi_platform/ui/data/repositories/admin/admin_repository.dart';
import 'package:anime_multi_platform/shared/widgets/poster_image.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../widgets/admin_video_card.dart';
import '../widgets/admin_widgets.dart';

enum _ManageTab { seasons, episodes, videos, images }

const _imageExtensions = ['jpg', 'jpeg', 'png', 'webp', 'gif', 'avif'];

/// Gestión de temporadas, episodios, vídeos, subtítulos e imágenes de un medio.
class AdminMediaManageView extends StatefulWidget {
  const AdminMediaManageView({
    super.key,
    required this.mediaId,
    required this.onBack,
    required this.onEdit,
  });

  final int mediaId;
  final VoidCallback onBack;
  final VoidCallback onEdit;

  @override
  State<AdminMediaManageView> createState() => _AdminMediaManageViewState();
}

class _AdminMediaManageViewState extends State<AdminMediaManageView> {
  AdminMediaDetail? _media;
  bool _loaded = false;
  bool _loading = true;
  bool _failed = false;
  String? _loadError;
  _ManageTab _tab = _ManageTab.seasons;

  // Temporadas
  int? _editingSeasonId;
  int _nextSeasonNumber = 1;
  final _seasonNumber = TextEditingController(text: '1');
  final _seasonTitle = TextEditingController();
  final _seasonSynopsis = TextEditingController();
  final _seasonYear = TextEditingController();
  bool _savingSeason = false;
  String? _seasonMessage;
  String? _seasonError;

  // Episodios
  int? _selectedSeasonId;
  final _episodeSearch = TextEditingController();
  AdminPage<AdminEpisodeSummary>? _episodePage;
  bool _episodesLoading = false;
  bool _episodesError = false;
  bool _episodeFormOpen = false;
  int? _editingEpisodeId;
  final _episodeNumber = TextEditingController(text: '1');
  final _episodeTitle = TextEditingController();
  final _episodeSynopsis = TextEditingController();
  final _episodeDuration = TextEditingController();
  final _episodeAirDate = TextEditingController();
  String _episodeStatus = 'ACTIVE';
  bool _savingEpisode = false;
  String? _episodeMessage;
  String? _episodeError;

  AdminEpisode? _selectedEpisode;
  int? _episodeTargetId;
  bool _episodeDetailLoading = false;
  int? _uploadingThumbnailId;

  // Imágenes
  List<AdminImage> _images = const [];
  bool _imagesLoading = false;
  String _imageOwnerType = 'MEDIA';
  int? _imageSeasonId;
  int? _imageEpisodeId;
  List<AdminEpisodeSummary> _imageEpisodes = const [];
  bool _imageEpisodesLoading = false;
  String _imageType = 'POSTER';
  final _imageAlt = TextEditingController();
  PickedFileData? _imageFile;
  bool _uploadingImage = false;
  int? _deletingImageId;
  String? _imageMessage;
  String? _imageError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      _loadMedia();
    }
  }

  @override
  void dispose() {
    _seasonNumber.dispose();
    _seasonTitle.dispose();
    _seasonSynopsis.dispose();
    _seasonYear.dispose();
    _episodeSearch.dispose();
    _episodeNumber.dispose();
    _episodeTitle.dispose();
    _episodeSynopsis.dispose();
    _episodeDuration.dispose();
    _episodeAirDate.dispose();
    _imageAlt.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------
  // Carga y sincronización
  // ---------------------------------------------------------------

  Future<void> _loadMedia() async {
    final repo = context.read<AdminRepository>();
    setState(() {
      _loading = true;
      _failed = false;
      _loadError = null;
    });
    try {
      final media = await repo.mediaDetail(widget.mediaId);
      if (!mounted) {
        return;
      }
      _applyMedia(media);
      setState(() => _loading = false);
      await _loadImages();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _failed = true;
        _loadError = messageFromError(error);
      });
    }
  }

  Future<void> _reloadMedia() async {
    final repo = context.read<AdminRepository>();
    try {
      final media = await repo.mediaDetail(widget.mediaId);
      if (!mounted) {
        return;
      }
      _applyMedia(media);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _seasonError = messageFromError(error));
    }
  }

  void _applyMedia(AdminMediaDetail media) {
    final seasons = media.seasons;
    var nextSeason = 1;
    for (final season in seasons) {
      if (season.seasonNumber >= nextSeason) {
        nextSeason = season.seasonNumber + 1;
      }
    }
    var selectedSeason = _selectedSeasonId;
    if (selectedSeason == null ||
        !seasons.any((season) => season.id == selectedSeason)) {
      selectedSeason = seasons.isEmpty ? null : seasons.first.id;
    }
    var imageSeason = _imageSeasonId;
    if (imageSeason == null ||
        !seasons.any((season) => season.id == imageSeason)) {
      imageSeason = seasons.isEmpty ? null : seasons.first.id;
    }
    setState(() {
      _media = media;
      _nextSeasonNumber = nextSeason;
      _selectedSeasonId = selectedSeason;
      _imageSeasonId = imageSeason;
      if (_editingSeasonId == null) {
        _seasonNumber.text = '$nextSeason';
      }
      if (selectedSeason == null) {
        _selectedEpisode = null;
        _episodeTargetId = null;
        _episodePage = null;
      }
    });
    if (selectedSeason != null) {
      _loadEpisodePage(_episodePage?.page ?? 0);
    }
    if (_imageOwnerType == 'EPISODE') {
      _loadImageEpisodes(imageSeason);
    }
  }

  void _setTab(_ManageTab tab) {
    setState(() {
      _tab = tab;
      _seasonMessage = null;
      _seasonError = null;
      _episodeMessage = null;
      _episodeError = null;
      _imageMessage = null;
      _imageError = null;
    });
    if (tab == _ManageTab.images) {
      _loadImages();
    }
  }

  // ---------------------------------------------------------------
  // Temporadas
  // ---------------------------------------------------------------

  void _resetSeasonForm() {
    setState(() {
      _editingSeasonId = null;
      _seasonNumber.text = '$_nextSeasonNumber';
      _seasonTitle.clear();
      _seasonSynopsis.clear();
      _seasonYear.clear();
    });
  }

  void _newSeason() {
    setState(() {
      _editingSeasonId = null;
      _seasonNumber.text = '$_nextSeasonNumber';
      _seasonTitle.clear();
      _seasonSynopsis.clear();
      _seasonYear.clear();
      _seasonMessage = null;
      _seasonError = null;
    });
  }

  void _editSeason(AdminSeason season) {
    setState(() {
      _editingSeasonId = season.id;
      _seasonNumber.text = '${season.seasonNumber}';
      _seasonTitle.text = season.title ?? '';
      _seasonSynopsis.text = season.synopsis ?? '';
      _seasonYear.text = season.releaseYear?.toString() ?? '';
      _seasonMessage = null;
      _seasonError = null;
    });
  }

  Future<void> _saveSeason() async {
    if (_savingSeason) {
      return;
    }
    final number = parseIntOrNull(_seasonNumber.text);
    if (number == null || number < 1) {
      setState(() {
        _seasonMessage = null;
        _seasonError = 'El número de temporada es obligatorio.';
      });
      return;
    }
    setState(() {
      _savingSeason = true;
      _seasonMessage = null;
      _seasonError = null;
    });
    final repo = context.read<AdminRepository>();
    final body = <String, dynamic>{
      'seasonNumber': number,
      if (cleanAdminText(_seasonTitle.text) != null)
        'title': cleanAdminText(_seasonTitle.text),
      if (cleanAdminText(_seasonSynopsis.text) != null)
        'synopsis': cleanAdminText(_seasonSynopsis.text),
      if (parseIntOrNull(_seasonYear.text) != null)
        'releaseYear': parseIntOrNull(_seasonYear.text),
    };
    try {
      if (_editingSeasonId != null) {
        await repo.updateSeason(_editingSeasonId!, body);
      } else {
        await repo.createSeason(widget.mediaId, body);
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _savingSeason = false;
        _seasonMessage = 'Temporada guardada correctamente.';
      });
      _resetSeasonForm();
      await _reloadMedia();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _savingSeason = false;
        _seasonError = messageFromError(error);
      });
    }
  }

  Future<void> _deleteSeason(AdminSeason season) async {
    final confirmed = await showAdminConfirm(
      context,
      title: 'Eliminar temporada',
      message:
          '¿Eliminar la temporada ${season.seasonNumber} y todos sus episodios?',
    );
    if (!confirmed || !mounted) {
      return;
    }
    setState(() {
      _seasonMessage = null;
      _seasonError = null;
    });
    try {
      await context.read<AdminRepository>().deleteSeason(season.id);
      if (!mounted) {
        return;
      }
      setState(() {
        _seasonMessage = 'Temporada eliminada.';
        if (_selectedSeasonId == season.id) {
          _selectedSeasonId = null;
          _episodePage = null;
          _selectedEpisode = null;
          _episodeTargetId = null;
        }
      });
      await _reloadMedia();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _seasonError = messageFromError(error));
    }
  }

  void _manageSeasonEpisodes(AdminSeason season) {
    _setTab(_ManageTab.episodes);
    _selectSeason(season.id);
  }

  // ---------------------------------------------------------------
  // Episodios
  // ---------------------------------------------------------------

  void _selectSeason(int? seasonId) {
    if (seasonId == null) {
      return;
    }
    setState(() {
      _selectedSeasonId = seasonId;
      _selectedEpisode = null;
      _episodeTargetId = null;
      _episodeFormOpen = false;
      _editingEpisodeId = null;
      _episodeSearch.clear();
      _episodePage = null;
      _episodeMessage = null;
      _episodeError = null;
    });
    _loadEpisodePage(0);
  }

  Future<void> _loadEpisodePage(int page) async {
    final seasonId = _selectedSeasonId;
    if (seasonId == null) {
      return;
    }
    final repo = context.read<AdminRepository>();
    setState(() {
      _episodesLoading = true;
      _episodesError = false;
    });
    try {
      final result = await repo.seasonEpisodes(
        seasonId,
        query: _episodeSearch.text,
        page: page,
        size: 24,
      );
      if (!mounted || _selectedSeasonId != seasonId) {
        return;
      }
      setState(() {
        _episodePage = result;
        _episodesLoading = false;
      });
    } catch (error) {
      if (!mounted || _selectedSeasonId != seasonId) {
        return;
      }
      setState(() {
        _episodesLoading = false;
        _episodesError = true;
        _episodeError = messageFromError(error);
      });
    }
  }

  void _searchEpisodes() {
    _loadEpisodePage(0);
  }

  void _clearEpisodeSearch() {
    _episodeSearch.clear();
    _loadEpisodePage(0);
  }

  void _changeEpisodePage(int page) {
    final current = _episodePage;
    if (current == null || page < 0 || page >= current.totalPages) {
      return;
    }
    _loadEpisodePage(page);
  }

  void _newEpisode() {
    if (_selectedSeasonId == null) {
      setState(() {
        _episodeMessage = null;
        _episodeError = 'Selecciona una temporada antes de crear episodios.';
      });
      return;
    }
    var last = 0;
    for (final episode
        in _episodePage?.content ?? const <AdminEpisodeSummary>[]) {
      if (episode.episodeNumber > last) {
        last = episode.episodeNumber;
      }
    }
    setState(() {
      _editingEpisodeId = null;
      _episodeNumber.text = '${last + 1}';
      _episodeTitle.clear();
      _episodeSynopsis.clear();
      _episodeDuration.clear();
      _episodeAirDate.clear();
      _episodeStatus = 'ACTIVE';
      _episodeFormOpen = true;
      _episodeMessage = null;
      _episodeError = null;
    });
  }

  void _editEpisode(AdminEpisodeSummary episode) {
    setState(() {
      _editingEpisodeId = episode.id;
      _episodeNumber.text = '${episode.episodeNumber}';
      _episodeTitle.text = episode.title ?? '';
      _episodeSynopsis.text = '';
      _episodeDuration.text = episode.durationSeconds?.toString() ?? '';
      _episodeAirDate.text = episode.airDate ?? '';
      _episodeStatus = episode.status;
      _episodeFormOpen = true;
      _episodeMessage = null;
      _episodeError = null;
    });
  }

  void _cancelEpisodeForm() {
    setState(() {
      _episodeFormOpen = false;
      _editingEpisodeId = null;
    });
  }

  Future<void> _saveEpisode() async {
    if (_savingEpisode) {
      return;
    }
    final title = _episodeTitle.text.trim();
    final number = parseIntOrNull(_episodeNumber.text);
    final seasonId = _selectedSeasonId;
    if (seasonId == null && _editingEpisodeId == null) {
      setState(() {
        _episodeMessage = null;
        _episodeError = 'Selecciona una temporada.';
      });
      return;
    }
    if (title.isEmpty) {
      setState(() {
        _episodeMessage = null;
        _episodeError = 'El título del episodio es obligatorio.';
      });
      return;
    }
    if (number == null || number < 1) {
      setState(() {
        _episodeMessage = null;
        _episodeError = 'El número de episodio es obligatorio.';
      });
      return;
    }
    final body = <String, dynamic>{
      'episodeNumber': number,
      'title': title,
      'status': _episodeStatus,
      if (cleanAdminText(_episodeSynopsis.text) != null)
        'synopsis': cleanAdminText(_episodeSynopsis.text),
      if (parseIntOrNull(_episodeDuration.text) != null)
        'durationSeconds': parseIntOrNull(_episodeDuration.text),
      if (cleanAdminText(_episodeAirDate.text) != null)
        'airDate': cleanAdminText(_episodeAirDate.text),
    };
    setState(() {
      _savingEpisode = true;
      _episodeMessage = null;
      _episodeError = null;
    });
    final repo = context.read<AdminRepository>();
    try {
      if (_editingEpisodeId != null) {
        await repo.updateEpisode(_editingEpisodeId!, body);
      } else {
        await repo.createEpisode(seasonId!, body);
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _savingEpisode = false;
        _episodeMessage = 'Episodio guardado correctamente.';
        _episodeFormOpen = false;
        _editingEpisodeId = null;
      });
      await _reloadMedia();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _savingEpisode = false;
        _episodeError = messageFromError(error);
      });
    }
  }

  Future<void> _deleteEpisode(AdminEpisodeSummary episode) async {
    final confirmed = await showAdminConfirm(
      context,
      title: 'Eliminar episodio',
      message:
          '¿Eliminar el episodio ${episode.episodeNumber} «${episode.title ?? ''}»?',
    );
    if (!confirmed || !mounted) {
      return;
    }
    setState(() {
      _episodeMessage = null;
      _episodeError = null;
    });
    try {
      await context.read<AdminRepository>().deleteEpisode(episode.id);
      if (!mounted) {
        return;
      }
      setState(() {
        _episodeMessage = 'Episodio eliminado.';
        if (_selectedEpisode?.id == episode.id) {
          _selectedEpisode = null;
          _episodeTargetId = null;
        }
      });
      await _reloadMedia();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _episodeError = messageFromError(error));
    }
  }

  Future<void> _loadEpisodeDetail(int id) async {
    final repo = context.read<AdminRepository>();
    setState(() {
      _episodeDetailLoading = true;
      _episodeTargetId = id;
      if (_selectedEpisode?.id != id) {
        _selectedEpisode = null;
      }
    });
    try {
      final episode = await repo.episodeDetail(id);
      if (!mounted || _episodeTargetId != id) {
        return;
      }
      setState(() {
        _selectedEpisode = episode;
        _episodeDetailLoading = false;
      });
    } catch (error) {
      if (!mounted || _episodeTargetId != id) {
        return;
      }
      setState(() {
        _episodeDetailLoading = false;
        _episodeError = messageFromError(error);
      });
    }
  }

  void _manageEpisodeVideos(AdminEpisodeSummary episode) {
    _loadEpisodeDetail(episode.id);
  }

  void _refreshSelectedEpisode() {
    final id = _selectedEpisode?.id ?? _episodeTargetId;
    if (id != null) {
      _loadEpisodeDetail(id);
    }
    if (_selectedSeasonId != null) {
      _loadEpisodePage(_episodePage?.page ?? 0);
    }
  }

  void _closeSelectedEpisode() {
    setState(() {
      _selectedEpisode = null;
      _episodeTargetId = null;
      _episodeDetailLoading = false;
    });
  }

  Future<void> _uploadEpisodeThumbnail(AdminEpisodeSummary episode) async {
    if (_uploadingThumbnailId != null) {
      return;
    }
    try {
      final file = await pickAdminFile(
        label: 'Miniatura',
        extensions: _imageExtensions,
      );
      if (!mounted || file == null) {
        return;
      }
      setState(() {
        _uploadingThumbnailId = episode.id;
        _episodeMessage = null;
        _episodeError = null;
      });
      await _uploadReplacingImage(
        'EPISODE',
        episode.id,
        'THUMBNAIL',
        file,
        'Miniatura E${episode.episodeNumber}',
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _uploadingThumbnailId = null;
        _episodeMessage = 'Miniatura actualizada correctamente.';
      });
      await _loadEpisodePage(_episodePage?.page ?? 0);
      if (_selectedEpisode?.id == episode.id ||
          _episodeTargetId == episode.id) {
        await _loadEpisodeDetail(episode.id);
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _uploadingThumbnailId = null;
        _episodeError = messageFromError(error);
      });
    }
  }

  // ---------------------------------------------------------------
  // Imágenes
  // ---------------------------------------------------------------

  List<String> get _availableImageTypes {
    return switch (_imageOwnerType) {
      'SEASON' => const ['POSTER', 'BACKDROP'],
      'EPISODE' => const ['THUMBNAIL'],
      _ => const ['POSTER', 'BACKDROP', 'GALLERY', 'LOGO'],
    };
  }

  String get _effectiveImageType {
    final available = _availableImageTypes;
    return available.contains(_imageType) ? _imageType : available.first;
  }

  int? get _imageOwnerId {
    return switch (_imageOwnerType) {
      'SEASON' => _imageSeasonId,
      'EPISODE' => _imageEpisodeId,
      _ => widget.mediaId,
    };
  }

  String get _imageOwnerLabel {
    switch (_imageOwnerType) {
      case 'SEASON':
        final seasons = _media?.seasons ?? const <AdminSeason>[];
        AdminSeason? season;
        for (final item in seasons) {
          if (item.id == _imageSeasonId) {
            season = item;
            break;
          }
        }
        if (season == null) {
          return 'esta temporada';
        }
        final title = season.title?.trim() ?? '';
        return 'Temporada ${season.seasonNumber}${title.isEmpty ? '' : ' · $title'}';
      case 'EPISODE':
        AdminEpisodeSummary? episode;
        for (final item in _imageEpisodes) {
          if (item.id == _imageEpisodeId) {
            episode = item;
            break;
          }
        }
        if (episode == null) {
          return 'este episodio';
        }
        return 'Episodio ${episode.episodeNumber} · ${episode.title ?? ''}';
      default:
        return _media?.title ?? 'este medio';
    }
  }

  String _imageTypeLabel(String type) {
    return switch (type) {
      'POSTER' => 'Póster',
      'BACKDROP' => 'Fondo',
      'GALLERY' => 'Galería',
      'LOGO' => 'Logotipo',
      'THUMBNAIL' => 'Miniatura',
      _ => type,
    };
  }

  Future<void> _loadImages() async {
    final ownerType = _imageOwnerType;
    final ownerId = _imageOwnerId;
    if (ownerId == null) {
      if (mounted) {
        setState(() {
          _images = const [];
          _imagesLoading = false;
        });
      }
      return;
    }
    final repo = context.read<AdminRepository>();
    setState(() => _imagesLoading = true);
    try {
      final images = await repo.images(ownerType, ownerId);
      if (!mounted ||
          ownerType != _imageOwnerType ||
          ownerId != _imageOwnerId) {
        return;
      }
      setState(() {
        _images = images;
        _imagesLoading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _images = const [];
        _imagesLoading = false;
        _imageError = messageFromError(error);
      });
    }
  }

  Future<void> _loadImageEpisodes(int? seasonId) async {
    if (seasonId == null) {
      if (mounted) {
        setState(() {
          _imageEpisodes = const [];
          _imageEpisodesLoading = false;
        });
      }
      return;
    }
    final repo = context.read<AdminRepository>();
    setState(() => _imageEpisodesLoading = true);
    try {
      final page = await repo.seasonEpisodes(seasonId, page: 0, size: 200);
      if (!mounted || _imageSeasonId != seasonId) {
        return;
      }
      setState(() {
        _imageEpisodes = page.content;
        _imageEpisodesLoading = false;
      });
    } catch (_) {
      if (!mounted || _imageSeasonId != seasonId) {
        return;
      }
      setState(() {
        _imageEpisodes = const [];
        _imageEpisodesLoading = false;
      });
    }
  }

  void _setImageOwner(String type) {
    setState(() {
      _imageOwnerType = type;
      _imageEpisodeId = null;
      _imageMessage = null;
      _imageError = null;
      if (type != 'MEDIA') {
        final seasons = _media?.seasons ?? const <AdminSeason>[];
        if (_imageSeasonId == null ||
            !seasons.any((season) => season.id == _imageSeasonId)) {
          _imageSeasonId = seasons.isEmpty ? null : seasons.first.id;
        }
      }
      _imageType = _availableImageTypes.first;
    });
    if (type == 'EPISODE') {
      _loadImageEpisodes(_imageSeasonId);
    }
    _loadImages();
  }

  void _selectImageSeason(int? seasonId) {
    setState(() {
      _imageSeasonId = seasonId;
      _imageEpisodeId = null;
      _imageMessage = null;
      _imageError = null;
      _imageType = _effectiveImageType;
    });
    if (_imageOwnerType == 'EPISODE') {
      _loadImageEpisodes(seasonId);
    }
    _loadImages();
  }

  void _selectImageEpisode(int? episodeId) {
    setState(() {
      _imageEpisodeId = episodeId;
      _imageMessage = null;
      _imageError = null;
    });
    _loadImages();
  }

  Future<void> _pickImageFile() async {
    try {
      final file = await pickAdminFile(
        label: 'Imagen',
        extensions: _imageExtensions,
      );
      if (!mounted || file == null) {
        return;
      }
      setState(() {
        _imageFile = file;
        _imageMessage = null;
        _imageError = null;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _imageError = messageFromError(error));
    }
  }

  Future<void> _uploadReplacingImage(
    String ownerType,
    int ownerId,
    String imageType,
    PickedFileData file,
    String? altText,
  ) async {
    final repo = context.read<AdminRepository>();
    final existing = await repo.images(ownerType, ownerId);
    if (imageType != 'GALLERY') {
      for (final image in existing) {
        if (image.imageType == imageType) {
          await repo.deleteImage(image.id);
        }
      }
    }
    await repo.uploadImage(
      ownerType: ownerType,
      ownerId: ownerId,
      imageType: imageType,
      bytes: file.bytes,
      filename: file.name,
      altText: cleanAdminText(altText),
    );
  }

  Future<void> _uploadImage() async {
    if (_uploadingImage) {
      return;
    }
    final file = _imageFile;
    if (file == null) {
      setState(() {
        _imageMessage = null;
        _imageError = 'Selecciona un archivo de imagen.';
      });
      return;
    }
    final ownerId = _imageOwnerId;
    if (ownerId == null) {
      setState(() {
        _imageMessage = null;
        _imageError = 'Selecciona el propietario de la imagen.';
      });
      return;
    }
    final ownerType = _imageOwnerType;
    final imageType = _effectiveImageType;
    setState(() {
      _uploadingImage = true;
      _imageMessage = null;
      _imageError = null;
    });
    try {
      await _uploadReplacingImage(
        ownerType,
        ownerId,
        imageType,
        file,
        _imageAlt.text,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _uploadingImage = false;
        _imageFile = null;
        _imageAlt.clear();
        _imageMessage = 'Imagen subida correctamente.';
      });
      await _loadImages();
      if (ownerType == 'MEDIA' || ownerType == 'SEASON') {
        await _reloadMedia();
      } else if (ownerType == 'EPISODE') {
        await _loadEpisodePage(_episodePage?.page ?? 0);
        if (_selectedEpisode?.id == ownerId || _episodeTargetId == ownerId) {
          await _loadEpisodeDetail(ownerId);
        }
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _uploadingImage = false;
        _imageError = messageFromError(error);
      });
    }
  }

  Future<void> _deleteImage(AdminImage image) async {
    final confirmed = await showAdminConfirm(
      context,
      title: 'Eliminar imagen',
      message: '¿Eliminar la imagen ${image.imageType}?',
    );
    if (!confirmed || !mounted) {
      return;
    }
    final ownerType = _imageOwnerType;
    final ownerId = _imageOwnerId;
    setState(() {
      _deletingImageId = image.id;
      _imageMessage = null;
      _imageError = null;
    });
    try {
      await context.read<AdminRepository>().deleteImage(image.id);
      if (!mounted) {
        return;
      }
      setState(() {
        _deletingImageId = null;
        _imageMessage = 'Imagen eliminada.';
      });
      await _loadImages();
      if (ownerType == 'MEDIA' || ownerType == 'SEASON') {
        await _reloadMedia();
      } else if (ownerType == 'EPISODE' && ownerId != null) {
        await _loadEpisodePage(_episodePage?.page ?? 0);
        if (_selectedEpisode?.id == ownerId || _episodeTargetId == ownerId) {
          await _loadEpisodeDetail(ownerId);
        }
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _deletingImageId = null;
        _imageError = messageFromError(error);
      });
    }
  }

  // ---------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final media = _media;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminSectionHeader(
          title: media?.title ?? 'Gestionar medio',
          description: 'Temporadas, episodios, fuentes de vídeo, subtítulos e imágenes de este título.',
          actions: [
            AdminButton(
              label: 'Editar ficha',
              icon: Icons.edit_outlined,
              secondary: true,
              onPressed: widget.onEdit,
            ),
            if (media != null)
              AdminButton(
                label: 'Ver público',
                icon: Icons.open_in_new,
                secondary: true,
                onPressed: () =>
                    context.push('/media/${Uri.encodeComponent(media.slug)}'),
              ),
            AdminButton(
              label: 'Volver a medios',
              icon: Icons.arrow_back,
              secondary: true,
              onPressed: widget.onBack,
            ),
          ],
        ),
        if (_loading) const AdminLoading(message: 'Cargando el medio...'),
        if (_failed && !_loading)
          AdminCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No se pudo cargar el medio.',
                  style: TextStyle(color: palette.textPrimary),
                ),
                if (_loadError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _loadError!,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                AdminButton(
                  label: 'Reintentar',
                  icon: Icons.refresh,
                  secondary: true,
                  small: true,
                  onPressed: _loadMedia,
                ),
              ],
            ),
          ),
        if (!_loading && !_failed && media != null) ...[
          _buildTabs(palette, media),
          const SizedBox(height: 14),
          if (_tab == _ManageTab.seasons) _buildSeasonsTab(palette, media),
          if (_tab == _ManageTab.episodes) _buildEpisodesTab(palette, media),
          if (_tab == _ManageTab.videos) _buildVideosTab(palette, media),
          if (_tab == _ManageTab.images) _buildImagesTab(palette, media),
        ],
      ],
    );
  }

  Widget _buildTabs(AppPalette palette, AdminMediaDetail media) {
    final tabs = [
      (
        tab: _ManageTab.seasons,
        label: 'Temporadas',
        count: media.seasons.length,
      ),
      (tab: _ManageTab.episodes, label: 'Episodios', count: media.episodeCount),
      (tab: _ManageTab.videos, label: 'Vídeos', count: media.videos.length),
      (tab: _ManageTab.images, label: 'Imágenes', count: _images.length),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final item in tabs)
          Material(
            color: _tab == item.tab ? palette.accentSoft : palette.surface,
            borderRadius: BorderRadius.circular(10),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _setTab(item.tab),
              focusColor: palette.accentSoft,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _tab == item.tab ? palette.accent : palette.border,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      item.label,
                      style: TextStyle(
                        color: _tab == item.tab
                            ? palette.accent
                            : palette.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 6),
                    AdminBadge(
                      text: '${item.count}',
                      color: _tab == item.tab
                          ? palette.accent
                          : palette.textSecondary,
                      outlined: _tab != item.tab,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSeasonsTab(AppPalette palette, AdminMediaDetail media) {
    final seasons = media.seasons;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminCard(
          title: _editingSeasonId != null
              ? 'Editar temporada'
              : 'Nueva temporada',
          subtitle: 'Las temporadas agrupan los episodios de una serie, OVA o especial.',
          trailing: _editingSeasonId != null
              ? AdminLinkButton(
                  label: 'Cancelar edición',
                  onPressed: _newSeason,
                )
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_seasonMessage != null)
                AdminBanner(message: _seasonMessage!, isError: false),
              if (_seasonError != null) AdminBanner(message: _seasonError!),
              AdminFormGrid(
                children: [
                  AdminField(
                    label: 'Número de temporada *',
                    child: AdminInput(
                      controller: _seasonNumber,
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  AdminField(
                    label: 'Año de estreno',
                    child: AdminInput(
                      controller: _seasonYear,
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              AdminField(
                label: 'Título',
                child: AdminInput(
                  controller: _seasonTitle,
                  hint: 'Temporada 1',
                ),
              ),
              const SizedBox(height: 14),
              AdminField(
                label: 'Sinopsis',
                child: AdminInput(controller: _seasonSynopsis, maxLines: 3),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  AdminButton(
                    label: _savingSeason
                        ? 'Guardando…'
                        : _editingSeasonId != null
                        ? 'Guardar temporada'
                        : 'Crear temporada',
                    icon: Icons.save_outlined,
                    busy: _savingSeason,
                    onPressed: _saveSeason,
                  ),
                  if (_editingSeasonId != null)
                    AdminButton(
                      label: 'Descartar cambios',
                      secondary: true,
                      onPressed: _newSeason,
                    ),
                ],
              ),
            ],
          ),
        ),
        AdminCard(
          title: 'Temporadas registradas',
          subtitle: '${seasons.length} en este título.',
          child: seasons.isEmpty
              ? const AdminEmptyState(
                  icon: Icons.layers_outlined,
                  title: 'Todavía no hay temporadas',
                  message:
                      'Crea la primera temporada con el formulario de arriba.',
                )
              : AdminDataTable(
                  minWidth: 760,
                  columns: const [
                    AdminTableColumn('Temp.', width: 64),
                    AdminTableColumn('Título', flex: 3),
                    AdminTableColumn('Episodios', width: 84),
                    AdminTableColumn('Año', width: 64),
                    AdminTableColumn('', width: 210),
                  ],
                  rows: [
                    for (final season in seasons)
                      [
                        AdminBadge(text: 'T${season.seasonNumber}'),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              (season.title ?? '').trim().isEmpty
                                  ? 'Temporada ${season.seasonNumber}'
                                  : season.title!,
                              style: TextStyle(
                                color: palette.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            if ((season.synopsis ?? '').trim().isNotEmpty)
                              Text(
                                season.synopsis!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textSecondary,
                                  fontSize: 11.5,
                                ),
                              ),
                          ],
                        ),
                        Text(
                          '${season.episodeCount}',
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          season.releaseYear?.toString() ?? '—',
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                        Wrap(
                          spacing: 2,
                          children: [
                            AdminLinkButton(
                              label: 'Editar',
                              onPressed: () => _editSeason(season),
                            ),
                            AdminLinkButton(
                              label: 'Episodios',
                              onPressed: () => _manageSeasonEpisodes(season),
                            ),
                            AdminLinkButton(
                              label: 'Eliminar',
                              danger: true,
                              onPressed: () => _deleteSeason(season),
                            ),
                          ],
                        ),
                      ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildEpisodesTab(AppPalette palette, AdminMediaDetail media) {
    final seasons = media.seasons;
    final page = _episodePage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminCard(
          title: 'Episodios',
          subtitle: 'Selecciona una temporada, busca y gestiona sus episodios.',
          trailing: AdminButton(
            label: 'Nuevo episodio',
            icon: Icons.add,
            small: true,
            onPressed: _selectedSeasonId == null ? null : _newEpisode,
          ),
          child: seasons.isEmpty
              ? AdminEmptyState(
                  icon: Icons.layers_outlined,
                  title: 'Primero crea una temporada',
                  message: 'Los episodios siempre pertenecen a una temporada.',
                  action: AdminButton(
                    label: 'Ir a temporadas',
                    secondary: true,
                    small: true,
                    onPressed: () => _setTab(_ManageTab.seasons),
                  ),
                )
              : Column(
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
                            label: 'Temporada',
                            child: AdminDropdown<int>(
                              value:
                                  seasons.any(
                                    (season) => season.id == _selectedSeasonId,
                                  )
                                  ? _selectedSeasonId!
                                  : seasons.first.id,
                              items: [
                                for (final season in seasons)
                                  DropdownMenuItem(
                                    value: season.id,
                                    child: Text(
                                      'Temporada ${season.seasonNumber} · ${(season.title ?? '').trim().isEmpty ? 'Sin título' : season.title}',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: _selectSeason,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 260,
                          child: AdminField(
                            label: 'Buscar episodios',
                            child: AdminInput(
                              controller: _episodeSearch,
                              hint: 'Título o número…',
                              icon: Icons.search,
                              onSubmitted: (_) => _searchEpisodes(),
                            ),
                          ),
                        ),
                        AdminButton(
                          label: 'Buscar',
                          secondary: true,
                          small: true,
                          onPressed: _searchEpisodes,
                        ),
                        if (_episodeSearch.text.isNotEmpty)
                          AdminLinkButton(
                            label: 'Limpiar',
                            muted: true,
                            onPressed: _clearEpisodeSearch,
                          ),
                      ],
                    ),
                    if (_episodeMessage != null) ...[
                      const SizedBox(height: 12),
                      AdminBanner(message: _episodeMessage!, isError: false),
                    ],
                    if (_episodeError != null) ...[
                      const SizedBox(height: 12),
                      AdminBanner(message: _episodeError!),
                    ],
                    if (_episodeFormOpen) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(14),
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
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _editingEpisodeId != null
                                            ? 'Editar episodio'
                                            : 'Nuevo episodio',
                                        style: TextStyle(
                                          color: palette.textPrimary,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        'Los datos se muestran en la pantalla pública de la temporada.',
                                        style: TextStyle(
                                          color: palette.textSecondary,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                AdminLinkButton(
                                  label: 'Cancelar',
                                  onPressed: _cancelEpisodeForm,
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            AdminFormGrid(
                              children: [
                                AdminField(
                                  label: 'Número *',
                                  child: AdminInput(
                                    controller: _episodeNumber,
                                    keyboardType: TextInputType.number,
                                  ),
                                ),
                                AdminField(
                                  label: 'Estado',
                                  child: AdminDropdown<String>(
                                    value: _episodeStatus,
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'ACTIVE',
                                        child: Text('Activo'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'INACTIVE',
                                        child: Text('Inactivo'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'UPCOMING',
                                        child: Text('Próximamente'),
                                      ),
                                    ],
                                    onChanged: (value) =>
                                        setState(() => _episodeStatus = value),
                                  ),
                                ),
                                AdminField(
                                  label: 'Duración (segundos)',
                                  child: AdminInput(
                                    controller: _episodeDuration,
                                    keyboardType: TextInputType.number,
                                  ),
                                ),
                                AdminField(
                                  label: 'Fecha de emisión',
                                  child: AdminInput(
                                    controller: _episodeAirDate,
                                    hint: 'AAAA-MM-DD',
                                    icon: Icons.event_outlined,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            AdminField(
                              label: 'Título *',
                              child: AdminInput(controller: _episodeTitle),
                            ),
                            const SizedBox(height: 14),
                            AdminField(
                              label: 'Sinopsis',
                              child: AdminInput(
                                controller: _episodeSynopsis,
                                maxLines: 3,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                AdminButton(
                                  label: _savingEpisode
                                      ? 'Guardando…'
                                      : _editingEpisodeId != null
                                      ? 'Guardar episodio'
                                      : 'Crear episodio',
                                  icon: Icons.save_outlined,
                                  busy: _savingEpisode,
                                  small: true,
                                  onPressed: _saveEpisode,
                                ),
                                AdminButton(
                                  label: 'Cancelar',
                                  secondary: true,
                                  small: true,
                                  onPressed: _cancelEpisodeForm,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    if (_episodesLoading && page == null)
                      const AdminLoading(message: 'Cargando episodios...')
                    else if (_episodesError && page == null)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'No se pudieron cargar los episodios.',
                            style: TextStyle(color: palette.textSecondary),
                          ),
                          const SizedBox(height: 10),
                          AdminButton(
                            label: 'Reintentar',
                            secondary: true,
                            small: true,
                            onPressed: () => _loadEpisodePage(0),
                          ),
                        ],
                      )
                    else if (page != null) ...[
                      if (_episodesLoading)
                        const AdminLoading(
                          message: 'Actualizando episodios...',
                        ),
                      if (!_episodesLoading && page.content.isEmpty)
                        AdminEmptyState(
                          icon: Icons.video_library_outlined,
                          title: 'No hay episodios',
                          message: _episodeSearch.text.trim().isNotEmpty
                              ? 'Ningún episodio coincide con la búsqueda.'
                              : 'Esta temporada todavía no tiene episodios.',
                        )
                      else if (page.content.isNotEmpty)
                        _buildEpisodeTable(palette, page.content),
                      AdminPagination(
                        page: page.page,
                        totalPages: page.totalPages,
                        totalElements: page.totalElements,
                        itemLabel: 'episodio(s)',
                        onPage: _changeEpisodePage,
                      ),
                    ],
                    if (_episodeDetailLoading && _selectedEpisode == null) ...[
                      const SizedBox(height: 8),
                      const AdminLoading(
                        message: 'Cargando vídeos del episodio...',
                      ),
                    ],
                    if (_selectedEpisode != null) ...[
                      const SizedBox(height: 14),
                      _buildEpisodeVideosPanel(palette, _selectedEpisode!),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildEpisodeTable(
    AppPalette palette,
    List<AdminEpisodeSummary> episodes,
  ) {
    final config = context.read<AppConfig>();
    return AdminDataTable(
      minWidth: 920,
      columns: const [
        AdminTableColumn('N.º', width: 50),
        AdminTableColumn('Miniatura', width: 128),
        AdminTableColumn('Título', flex: 3),
        AdminTableColumn('Estado', width: 100),
        AdminTableColumn('Duración', width: 78),
        AdminTableColumn('Fuentes', width: 72),
        AdminTableColumn('', width: 200),
      ],
      rows: [
        for (final episode in episodes)
          [
            Text(
              '${episode.episodeNumber}',
              style: TextStyle(
                color: palette.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 4,
              children: [
                AdminThumb(
                  url: config.resolveUrl(episode.thumbnailUrl),
                  width: 62,
                  height: 36,
                  placeholderIcon: Icons.image_outlined,
                ),
                AdminLinkButton(
                  label: _uploadingThumbnailId == episode.id
                      ? 'Subiendo…'
                      : episode.thumbnailUrl?.trim().isNotEmpty == true
                      ? 'Cambiar'
                      : 'Subir',
                  onPressed: _uploadingThumbnailId == null
                      ? () => _uploadEpisodeThumbnail(episode)
                      : null,
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  episode.title ?? '',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                if ((episode.airDate ?? '').trim().isNotEmpty)
                  Text(
                    episode.airDate!,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
              ],
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: AdminBadge(text: adminEpisodeStatusLabel(episode.status)),
            ),
            Text(
              formatAdminDuration(episode.durationSeconds),
              style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
            ),
            Text(
              '${episode.videoCount}',
              style: TextStyle(color: palette.textPrimary, fontSize: 12.5),
            ),
            Wrap(
              spacing: 2,
              children: [
                AdminLinkButton(
                  label: 'Editar',
                  onPressed: () => _editEpisode(episode),
                ),
                AdminLinkButton(
                  label: 'Vídeos',
                  onPressed: () => _manageEpisodeVideos(episode),
                ),
                AdminLinkButton(
                  label: 'Eliminar',
                  danger: true,
                  onPressed: () => _deleteEpisode(episode),
                ),
              ],
            ),
          ],
      ],
    );
  }

  Widget _buildEpisodeVideosPanel(AppPalette palette, AdminEpisode episode) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Episodio ${episode.episodeNumber} · ${episode.title ?? ''}',
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Fuentes de vídeo, subtítulos y archivos de este episodio.',
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              AdminLinkButton(
                label: 'Cerrar',
                onPressed: _closeSelectedEpisode,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (episode.videos.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Este episodio todavía no tiene fuentes. Añade una URL o sube un archivo.',
                style: TextStyle(color: palette.textSecondary, fontSize: 13),
              ),
            )
          else
            for (final video in episode.videos)
              AdminVideoCard(
                key: ValueKey('episode-video-${video.id}'),
                video: video,
                onChanged: _refreshSelectedEpisode,
              ),
          AdminVideoCreator(
            key: ValueKey('episode-video-creator-${episode.id}'),
            episodeId: episode.id,
            onChanged: _refreshSelectedEpisode,
          ),
        ],
      ),
    );
  }

  Widget _buildVideosTab(AppPalette palette, AdminMediaDetail media) {
    return AdminCard(
      title: 'Vídeos del título',
      subtitle: 'Fuentes asociadas directamente a la ficha, pensadas para películas y especiales.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (media.videos.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Todavía no hay fuentes de vídeo para este título.',
                style: TextStyle(color: palette.textSecondary, fontSize: 13),
              ),
            )
          else
            for (final video in media.videos)
              AdminVideoCard(
                key: ValueKey('media-video-${video.id}'),
                video: video,
                onChanged: _reloadMedia,
              ),
          const SizedBox(height: 4),
          AdminVideoCreator(mediaId: widget.mediaId, onChanged: _reloadMedia),
        ],
      ),
    );
  }

  Widget _buildImagesTab(AppPalette palette, AdminMediaDetail media) {
    final seasons = media.seasons;
    final availableTypes = _availableImageTypes;
    final imageType = _effectiveImageType;
    final config = context.read<AppConfig>();
    final seasonsHasSelection =
        _imageSeasonId != null &&
        seasons.any((season) => season.id == _imageSeasonId);
    final seasonValue = seasonsHasSelection
        ? _imageSeasonId!
        : (seasons.isEmpty ? 0 : seasons.first.id);
    final episodeValue = _imageEpisodeId ?? 0;
    final episodeItems = <DropdownMenuItem<int>>[
      const DropdownMenuItem<int>(
        value: 0,
        child: Text('Selecciona un episodio'),
      ),
      for (final episode in _imageEpisodes)
        DropdownMenuItem<int>(
          value: episode.id,
          child: Text(
            'E${episode.episodeNumber} · ${episode.title ?? ''}',
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ];
    if (episodeValue != 0 &&
        !_imageEpisodes.any((episode) => episode.id == episodeValue)) {
      episodeItems.add(
        DropdownMenuItem<int>(
          value: episodeValue,
          child: Text('Episodio #$episodeValue'),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminCard(
          title: 'Subir imagen',
          subtitle: 'Elige si la imagen pertenece al medio, a una temporada o a un episodio.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_imageMessage != null)
                AdminBanner(message: _imageMessage!, isError: false),
              if (_imageError != null) AdminBanner(message: _imageError!),
              AdminFormGrid(
                children: [
                  AdminField(
                    label: 'Propietario',
                    child: AdminDropdown<String>(
                      value: _imageOwnerType,
                      items: const [
                        DropdownMenuItem(value: 'MEDIA', child: Text('Medio')),
                        DropdownMenuItem(
                          value: 'SEASON',
                          child: Text('Temporada'),
                        ),
                        DropdownMenuItem(
                          value: 'EPISODE',
                          child: Text('Episodio'),
                        ),
                      ],
                      onChanged: _setImageOwner,
                    ),
                  ),
                  if (_imageOwnerType != 'MEDIA')
                    AdminField(
                      label: 'Temporada',
                      child: seasons.isEmpty
                          ? Text(
                              'Este medio no tiene temporadas.',
                              style: TextStyle(
                                color: palette.textSecondary,
                                fontSize: 13,
                              ),
                            )
                          : AdminDropdown<int>(
                              value: seasonValue,
                              items: [
                                for (final season in seasons)
                                  DropdownMenuItem(
                                    value: season.id,
                                    child: Text(
                                      'Temporada ${season.seasonNumber} · ${(season.title ?? '').trim().isEmpty ? 'Sin título' : season.title}',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: _selectImageSeason,
                            ),
                    ),
                  if (_imageOwnerType == 'EPISODE')
                    AdminField(
                      label: 'Episodio',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AdminDropdown<int>(
                            value: episodeValue,
                            items: episodeItems,
                            onChanged: (value) =>
                                _selectImageEpisode(value == 0 ? null : value),
                          ),
                          if (_imageEpisodesLoading)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                'Cargando episodios...',
                                style: TextStyle(
                                  color: palette.textSecondary,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  AdminField(
                    label: 'Tipo de imagen',
                    child: AdminDropdown<String>(
                      value: availableTypes.contains(imageType)
                          ? imageType
                          : availableTypes.first,
                      items: [
                        for (final type in availableTypes)
                          DropdownMenuItem(
                            value: type,
                            child: Text(_imageTypeLabel(type)),
                          ),
                      ],
                      onChanged: (value) => setState(() => _imageType = value),
                    ),
                  ),
                  AdminField(
                    label: 'Texto alternativo',
                    child: AdminInput(controller: _imageAlt),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              AdminField(
                label: 'Archivo',
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surfaceElevated,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: palette.border),
                  ),
                  child: Text(
                    _imageFile?.name ?? 'Ningún archivo seleccionado',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _imageFile == null
                          ? palette.textSecondary
                          : palette.textPrimary,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  AdminButton(
                    label: 'Elegir archivo',
                    icon: Icons.attach_file,
                    secondary: true,
                    small: true,
                    onPressed: _uploadingImage ? null : _pickImageFile,
                  ),
                  AdminButton(
                    label: _uploadingImage ? 'Subiendo…' : 'Subir imagen',
                    icon: Icons.upload_file_outlined,
                    small: true,
                    busy: _uploadingImage,
                    onPressed: _imageFile == null || _imageOwnerId == null
                        ? null
                        : _uploadImage,
                  ),
                ],
              ),
            ],
          ),
        ),
        AdminCard(
          title: 'Imágenes de $_imageOwnerLabel',
          subtitle: '${_images.length} registradas.',
          trailing: AdminButton(
            label: 'Actualizar',
            icon: Icons.refresh,
            secondary: true,
            small: true,
            onPressed: _imagesLoading ? null : _loadImages,
          ),
          child: _imagesLoading
              ? const AdminLoading(message: 'Cargando imágenes...')
              : _images.isEmpty
              ? Text(
                  'Todavía no hay imágenes asociadas a ${_imageOwnerType == 'MEDIA' ? 'este título' : 'este propietario'}.',
                  style: TextStyle(color: palette.textSecondary, fontSize: 13),
                )
              : Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final image in _images)
                      Container(
                        width: 190,
                        decoration: BoxDecoration(
                          color: palette.surfaceElevated,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: palette.border),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            PosterImage(
                              url: config.resolveUrl(image.url),
                              width: 190,
                              height: 120,
                              borderRadius: BorderRadius.zero,
                            ),
                            Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  AdminBadge(
                                    text: _imageTypeLabel(image.imageType),
                                  ),
                                  if ((image.altText ?? '')
                                      .trim()
                                      .isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      image.altText!,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: palette.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 4),
                                  AdminLinkButton(
                                    label: _deletingImageId == image.id
                                        ? 'Eliminando…'
                                        : 'Eliminar',
                                    danger: true,
                                    onPressed: _deletingImageId == null
                                        ? () => _deleteImage(image)
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
