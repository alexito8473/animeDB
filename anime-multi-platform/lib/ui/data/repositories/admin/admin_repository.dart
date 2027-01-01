import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/utils/json_utils.dart';
import '../../models/account/account_models.dart';
import '../../models/admin/admin_models.dart';
import '../../models/catalog/catalog_models.dart';
import '../../models/qr/qr_login_models.dart';

/// Acceso al panel de administración.
///
/// Reutiliza las cookies de sesión y el token CSRF de [ApiClient]. Todas las
/// respuestas se traducen a modelos propios para que la UI no conozca el JSON.
class AdminRepository {
  const AdminRepository(this._client);

  final ApiClient _client;

  // ---------------------------------------------------------------
  // Autenticación de administradores
  // ---------------------------------------------------------------

  Future<AdminBootstrapStatus> bootstrapStatus() async {
    final response = await _client.get<Map<String, dynamic>>(
      'api/auth/bootstrap-status',
    );
    return AdminBootstrapStatus.fromJson(_map(response.data));
  }

  Future<AdminSession> login({
    required String username,
    required String password,
    bool rememberMe = true,
  }) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/auth/login',
      data: {
        'username': username.trim(),
        'password': password,
        'rememberMe': rememberMe,
      },
    );
    return AdminSession.fromJson(_map(response.data));
  }

  /// Genera un QR temporal para abrir una sesión de administración.
  Future<QrLoginTicket> startQrLogin({bool rememberMe = true}) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/auth/qr/start',
      data: {'rememberMe': rememberMe},
    );
    return QrLoginTicket.fromJson(_map(response.data));
  }

  /// Consulta el estado del QR de administración. Al confirmarse devuelve la
  /// sesión que debe adoptar este dispositivo.
  Future<QrLoginPollResponse<AdminSession>> pollQrLogin(
    QrLoginTicket ticket,
  ) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/auth/qr/poll',
      data: {'ticket': ticket.ticket, 'claimToken': ticket.claimToken},
    );
    final data = _map(response.data);
    final sessionData = data['session'];
    return QrLoginPollResponse<AdminSession>(
      status: QrLoginStatus.fromWire(data['status']) ?? QrLoginStatus.expired,
      session: sessionData is Map
          ? AdminSession.fromJson(_map(sessionData))
          : null,
      expiresAt: DateTime.tryParse(asString(data['expiresAt']) ?? ''),
    );
  }

  /// Autoriza desde una sesión de administración activa el QR de otro equipo.
  Future<void> approveQrLogin(String qrData) async {
    await _client.post<Map<String, dynamic>>(
      'api/auth/qr/approve',
      data: {'qr': qrData.trim()},
    );
  }

  Future<AdminSession?> me() async {
    try {
      final response = await _client.get<Map<String, dynamic>>('api/auth/me');
      return AdminSession.fromJson(_map(response.data));
    } catch (_) {
      return null;
    }
  }

  Future<void> logout() async {
    try {
      await _client.post<dynamic>('api/auth/logout');
    } finally {
      await _client.clearSessionAdmin();
    }
  }

  Future<AdminOneTimePassword> registerPrimary({
    required String token,
    required String username,
    required String email,
    String? displayName,
  }) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/auth/register-primary',
      data: {
        'token': token.trim(),
        'username': username.trim(),
        'email': email.trim(),
        if (displayName != null && displayName.trim().isNotEmpty)
          'displayName': displayName.trim(),
      },
    );
    return AdminOneTimePassword.fromJson(_map(response.data));
  }

  Future<AdminSession> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/auth/change-password',
      data: {'currentPassword': currentPassword, 'newPassword': newPassword},
    );
    return AdminSession.fromJson(_map(response.data));
  }

  Future<String> forgotPassword(String email) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/auth/forgot-password',
      data: {'email': email.trim()},
    );
    return asNonEmptyString(_map(response.data)['message']);
  }

  Future<void> resetPassword({
    required String token,
    required String newPassword,
  }) async {
    await _client.post<Map<String, dynamic>>(
      'api/auth/reset-password',
      data: {'token': token.trim(), 'newPassword': newPassword},
    );
  }

  // ---------------------------------------------------------------
  // Administradores
  // ---------------------------------------------------------------

  Future<AdminPage<AdminUser>> admins({
    String? search,
    String? role,
    bool? active,
    int page = 0,
    int size = 20,
  }) async {
    final response = await _client.get<dynamic>(
      'api/admin/admins',
      queryParameters: {
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        if (role != null && role.isNotEmpty) 'role': role,
        'active': ?active,
        'page': page,
        'size': size,
      },
    );
    return AdminPage.fromJson(response.data, AdminUser.fromJson);
  }

  Future<List<AdminRole>> roles() async {
    final response = await _client.get<List<dynamic>>('api/admin/admins/roles');
    return asList(response.data)
        .map((item) => AdminRole.fromJson(asMap(item)))
        .toList(growable: false);
  }

  Future<AdminOneTimePassword> createAdmin({
    required String username,
    required String email,
    required String roleCode,
    String? displayName,
    bool mustChangePassword = true,
  }) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/admin/admins',
      data: {
        'username': username.trim(),
        'email': email.trim(),
        'roleCode': roleCode,
        if (displayName != null && displayName.trim().isNotEmpty)
          'displayName': displayName.trim(),
        'mustChangePassword': mustChangePassword,
      },
    );
    return AdminOneTimePassword.fromJson(_map(response.data));
  }

  Future<AdminUser> updateAdmin(
    int id, {
    String? email,
    String? displayName,
    String? roleCode,
    bool? active,
    bool? mustChangePassword,
  }) async {
    final response = await _client.put<Map<String, dynamic>>(
      'api/admin/admins/$id',
      data: {
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
        if (displayName != null) 'displayName': displayName.trim(),
        if (roleCode != null && roleCode.isNotEmpty) 'roleCode': roleCode,
        'active': ?active,
        'mustChangePassword': ?mustChangePassword,
      },
    );
    return AdminUser.fromJson(_map(response.data));
  }

  Future<AdminUser> setAdminActive(int id, bool active) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/admin/admins/$id/${active ? 'activate' : 'deactivate'}',
    );
    return AdminUser.fromJson(_map(response.data));
  }

  Future<AdminOneTimePassword> resetAdminPassword(
    int id, {
    bool mustChangePassword = true,
  }) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/admin/admins/$id/reset-password',
      data: {'mustChangePassword': mustChangePassword},
    );
    return AdminOneTimePassword.fromJson(_map(response.data));
  }

  // ---------------------------------------------------------------
  // Cuentas de usuario
  // ---------------------------------------------------------------

  Future<AdminPage<AdminAccountSummary>> accounts({
    String? search,
    String? status,
    int page = 0,
    int size = 20,
  }) async {
    final response = await _client.get<dynamic>(
      'api/admin/accounts',
      queryParameters: {
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        if (status != null && status.isNotEmpty) 'status': status,
        'page': page,
        'size': size,
      },
    );
    return AdminPage.fromJson(response.data, AdminAccountSummary.fromJson);
  }

  Future<AdminAccountDetail> account(int id) async {
    final response = await _client.get<Map<String, dynamic>>(
      'api/admin/accounts/$id',
    );
    return AdminAccountDetail.fromJson(_map(response.data));
  }

  Future<AdminAccountDetail> updateAccount(
    int id, {
    String? email,
    String? accountName,
    bool? emailVerified,
    List<Map<String, dynamic>>? profiles,
  }) async {
    final response = await _client.put<Map<String, dynamic>>(
      'api/admin/accounts/$id',
      data: {
        if (email != null) 'email': email.trim(),
        if (accountName != null) 'accountName': accountName.trim(),
        'emailVerified': ?emailVerified,
        'profiles': ?profiles,
      },
    );
    return AdminAccountDetail.fromJson(_map(response.data));
  }

  Future<AdminAccountDetail> suspendAccount(int id) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/admin/accounts/$id/suspend',
    );
    return AdminAccountDetail.fromJson(_map(response.data));
  }

  Future<AdminAccountDetail> reactivateAccount(int id) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/admin/accounts/$id/reactivate',
    );
    return AdminAccountDetail.fromJson(_map(response.data));
  }

  Future<AdminAccountDetail> deleteAccount(int id) async {
    final response = await _client.delete<Map<String, dynamic>>(
      'api/admin/accounts/$id',
    );
    return AdminAccountDetail.fromJson(_map(response.data));
  }

  Future<AdminAccountPasswordReset> resetAccountPassword(
    int id, {
    required String mode,
    String? password,
    required bool mustChangePassword,
  }) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/admin/accounts/$id/reset-password',
      data: {
        'mode': mode,
        'password': ?password,
        'mustChangePassword': mustChangePassword,
      },
    );
    return AdminAccountPasswordReset.fromJson(_map(response.data));
  }

  Future<AdminAccountDetail> forceAccountPasswordChange(
    int id, {
    required bool mustChangePassword,
  }) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/admin/accounts/$id/force-password-change',
      data: {'mustChangePassword': mustChangePassword},
    );
    return AdminAccountDetail.fromJson(_map(response.data));
  }

  Future<AdminAccountDetail> revokeAccountSessions(int id) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/admin/accounts/$id/revoke-sessions',
    );
    return AdminAccountDetail.fromJson(_map(response.data));
  }

  Future<AccountSummary> accountSummary(int id) async {
    final response = await _client.get<Map<String, dynamic>>(
      'api/admin/accounts/$id/summary',
    );
    return AccountSummary.fromJson(_map(response.data));
  }

  Future<List<MediaSummaryModel>> accountFavorites(int id) async {
    final response = await _client.get<List<dynamic>>(
      'api/admin/accounts/$id/favorites',
    );
    return asList(response.data)
        .map((item) => MediaSummaryModel.fromJson(asMap(item)))
        .toList(growable: false);
  }

  Future<List<RatedMedia>> accountRatings(int id) async {
    final response = await _client.get<List<dynamic>>(
      'api/admin/accounts/$id/ratings',
    );
    return asList(response.data)
        .map((item) => RatedMedia.fromJson(asMap(item)))
        .toList(growable: false);
  }

  Future<List<WatchProgress>> accountHistory(
    int id, {
    int limit = 50,
  }) async {
    final response = await _client.get<List<dynamic>>(
      'api/admin/accounts/$id/history',
      queryParameters: {'limit': limit},
    );
    return _accountProgressList(response.data);
  }

  Future<List<WatchProgress>> accountContinueWatching(
    int id, {
    int limit = 12,
  }) async {
    final response = await _client.get<List<dynamic>>(
      'api/admin/accounts/$id/continue-watching',
      queryParameters: {'limit': limit},
    );
    return _accountProgressList(response.data);
  }

  List<WatchProgress> _accountProgressList(Object? data) {
    return asList(data)
        .map(
          (item) => WatchProgress.fromJson(
            asMap(item),
            (value) => value == null ? null : Uri.tryParse(value),
          ),
        )
        .toList(growable: false);
  }

  // ---------------------------------------------------------------
  // Auditoría
  // ---------------------------------------------------------------

  Future<AdminPage<AdminAuditLog>> audit({
    String? search,
    String? action,
    DateTime? from,
    DateTime? to,
    int page = 0,
    int size = 30,
  }) async {
    final response = await _client.get<dynamic>(
      'api/admin/audit',
      queryParameters: {
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        if (action != null && action.isNotEmpty) 'action': action,
        if (from != null) 'from': from.toUtc().toIso8601String(),
        if (to != null) 'to': to.toUtc().toIso8601String(),
        'page': page,
        'size': size,
      },
    );
    return AdminPage.fromJson(response.data, AdminAuditLog.fromJson);
  }

  // ---------------------------------------------------------------
  // Géneros
  // ---------------------------------------------------------------

  Future<List<AdminGenre>> genres() async {
    final response = await _client.get<List<dynamic>>('api/genres');
    return asList(response.data)
        .map((item) => AdminGenre.fromJson(asMap(item)))
        .toList(growable: false);
  }

  Future<AdminGenre> createGenre({
    required String name,
    String? slug,
    String? description,
  }) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/admin/genres',
      data: {
        'name': name.trim(),
        if (slug != null && slug.trim().isNotEmpty) 'slug': slug.trim(),
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
      },
    );
    return AdminGenre.fromJson(_map(response.data));
  }

  Future<AdminGenre> updateGenre(
    int id, {
    required String name,
    String? slug,
    String? description,
  }) async {
    final response = await _client.put<Map<String, dynamic>>(
      'api/admin/genres/$id',
      data: {
        'name': name.trim(),
        if (slug != null && slug.trim().isNotEmpty) 'slug': slug.trim(),
        if (description != null) 'description': description.trim(),
      },
    );
    return AdminGenre.fromJson(_map(response.data));
  }

  Future<void> deleteGenre(int id) async {
    await _client.delete<dynamic>('api/admin/genres/$id');
  }

  // ---------------------------------------------------------------
  // Catálogo: medios, temporadas y episodios
  // ---------------------------------------------------------------

  Future<AdminPage<AdminMediaSummary>> mediaPage({
    String? query,
    String? category,
    String? format,
    String? status,
    String? genre,
    int? year,
    int page = 0,
    int size = 20,
  }) async {
    final response = await _client.get<dynamic>(
      'api/media',
      queryParameters: {
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
        if (category != null && category.isNotEmpty) 'category': category,
        if (format != null && format.isNotEmpty) 'format': format,
        if (status != null && status.isNotEmpty) 'status': status,
        if (genre != null && genre.isNotEmpty) 'genre': genre,
        'year': ?year,
        'page': page,
        'size': size,
      },
    );
    return AdminPage.fromJson(response.data, AdminMediaSummary.fromJson);
  }

  Future<List<AdminMediaSummary>> mediaOptions() async {
    final response = await _client.get<dynamic>(
      'api/media',
      queryParameters: {'page': 0, 'size': 100},
    );
    return asList(_map(response.data)['content'])
        .map((item) => AdminMediaSummary.fromJson(asMap(item)))
        .toList(growable: false);
  }

  Future<AdminMediaDetail> mediaDetail(int id) async {
    final response = await _client.get<Map<String, dynamic>>(
      'api/admin/media/$id',
    );
    return AdminMediaDetail.fromJson(_map(response.data));
  }

  Future<AdminMediaDetail> createMedia(Map<String, dynamic> body) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/admin/media',
      data: body,
    );
    return AdminMediaDetail.fromJson(_map(response.data));
  }

  Future<AdminMediaDetail> updateMedia(
    int id,
    Map<String, dynamic> body,
  ) async {
    final response = await _client.put<Map<String, dynamic>>(
      'api/admin/media/$id',
      data: body,
    );
    return AdminMediaDetail.fromJson(_map(response.data));
  }

  Future<void> deleteMedia(int id) async {
    await _client.delete<dynamic>('api/admin/media/$id');
  }

  Future<AdminSeason> createSeason(
    int mediaId,
    Map<String, dynamic> body,
  ) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/admin/media/$mediaId/seasons',
      data: body,
    );
    return AdminSeason.fromJson(_map(response.data));
  }

  Future<AdminSeason> seasonDetail(int id) async {
    final response = await _client.get<Map<String, dynamic>>(
      'api/admin/seasons/$id',
    );
    return AdminSeason.fromJson(_map(response.data));
  }

  Future<AdminPage<AdminEpisodeSummary>> seasonEpisodes(
    int seasonId, {
    String? query,
    int page = 0,
    int size = 24,
  }) async {
    final response = await _client.get<dynamic>(
      'api/admin/seasons/$seasonId/episodes',
      queryParameters: {
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
        'page': page,
        'size': size,
        'sort': 'episodeNumber,asc',
      },
    );
    return AdminPage.fromJson(response.data, AdminEpisodeSummary.fromJson);
  }

  Future<AdminSeason> updateSeason(int id, Map<String, dynamic> body) async {
    final response = await _client.put<Map<String, dynamic>>(
      'api/admin/seasons/$id',
      data: body,
    );
    return AdminSeason.fromJson(_map(response.data));
  }

  Future<void> deleteSeason(int id) async {
    await _client.delete<dynamic>('api/admin/seasons/$id');
  }

  Future<AdminEpisode> episodeDetail(int id) async {
    final response = await _client.get<Map<String, dynamic>>(
      'api/admin/episodes/$id',
    );
    return AdminEpisode.fromJson(_map(response.data));
  }

  Future<AdminEpisode> createEpisode(
    int seasonId,
    Map<String, dynamic> body,
  ) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/admin/seasons/$seasonId/episodes',
      data: body,
    );
    return AdminEpisode.fromJson(_map(response.data));
  }

  Future<AdminEpisode> updateEpisode(int id, Map<String, dynamic> body) async {
    final response = await _client.put<Map<String, dynamic>>(
      'api/admin/episodes/$id',
      data: body,
    );
    return AdminEpisode.fromJson(_map(response.data));
  }

  Future<void> deleteEpisode(int id) async {
    await _client.delete<dynamic>('api/admin/episodes/$id');
  }

  // ---------------------------------------------------------------
  // Vídeo y subtítulos
  // ---------------------------------------------------------------

  Future<AdminVideoSource> createVideoForMedia(
    int mediaId,
    Map<String, dynamic> body,
  ) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/admin/media/$mediaId/videos',
      data: body,
    );
    return AdminVideoSource.fromJson(_map(response.data));
  }

  Future<AdminVideoSource> createVideoForEpisode(
    int episodeId,
    Map<String, dynamic> body,
  ) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/admin/episodes/$episodeId/videos',
      data: body,
    );
    return AdminVideoSource.fromJson(_map(response.data));
  }

  Future<AdminVideoSource> updateVideo(
    int id,
    Map<String, dynamic> body,
  ) async {
    final response = await _client.put<Map<String, dynamic>>(
      'api/admin/videos/$id',
      data: body,
    );
    return AdminVideoSource.fromJson(_map(response.data));
  }

  Future<void> deleteVideo(int id) async {
    await _client.delete<dynamic>('api/admin/videos/$id');
  }

  Future<AdminVideoSource> uploadVideoForMedia(
    int mediaId, {
    required Uint8List bytes,
    required String filename,
    String? label,
    String? quality,
    String? audioLanguage,
    bool? primary,
    bool overwrite = false,
  }) async {
    final response = await _client.upload<Map<String, dynamic>>(
      'POST',
      'api/admin/media/$mediaId/videos/upload',
      queryParameters: {
        if (label != null && label.trim().isNotEmpty) 'label': label.trim(),
        if (quality != null && quality.trim().isNotEmpty)
          'quality': quality.trim(),
        if (audioLanguage != null && audioLanguage.trim().isNotEmpty)
          'audioLanguage': audioLanguage.trim(),
        'primary': ?primary,
        'overwrite': overwrite,
      },
      data: _fileForm(bytes, filename),
    );
    return AdminVideoSource.fromJson(_map(response.data));
  }

  Future<AdminVideoSource> uploadVideoForEpisode(
    int episodeId, {
    required Uint8List bytes,
    required String filename,
    String? label,
    String? quality,
    String? audioLanguage,
    bool? primary,
    bool overwrite = false,
  }) async {
    final response = await _client.upload<Map<String, dynamic>>(
      'POST',
      'api/admin/episodes/$episodeId/videos/upload',
      queryParameters: {
        if (label != null && label.trim().isNotEmpty) 'label': label.trim(),
        if (quality != null && quality.trim().isNotEmpty)
          'quality': quality.trim(),
        if (audioLanguage != null && audioLanguage.trim().isNotEmpty)
          'audioLanguage': audioLanguage.trim(),
        'primary': ?primary,
        'overwrite': overwrite,
      },
      data: _fileForm(bytes, filename),
    );
    return AdminVideoSource.fromJson(_map(response.data));
  }

  Future<AdminSubtitle> addSubtitle(
    int videoId, {
    required String languageCode,
    required String format,
    required String url,
    String? label,
    bool? defaultSubtitle,
  }) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/admin/videos/$videoId/subtitles',
      data: {
        'languageCode': languageCode.trim(),
        if (label != null && label.trim().isNotEmpty) 'label': label.trim(),
        'format': format,
        'url': url.trim(),
        'defaultSubtitle': ?defaultSubtitle,
      },
    );
    return AdminSubtitle.fromJson(_map(response.data));
  }

  Future<AdminSubtitle> uploadSubtitle(
    int videoId, {
    required Uint8List bytes,
    required String filename,
    required String languageCode,
    String? label,
    bool? defaultSubtitle,
  }) async {
    final response = await _client.upload<Map<String, dynamic>>(
      'POST',
      'api/admin/videos/$videoId/subtitles/upload',
      queryParameters: {
        'languageCode': languageCode.trim(),
        if (label != null && label.trim().isNotEmpty) 'label': label.trim(),
        'defaultSubtitle': ?defaultSubtitle,
      },
      data: _fileForm(bytes, filename),
    );
    return AdminSubtitle.fromJson(_map(response.data));
  }

  Future<AdminSubtitle> updateSubtitle(
    int id, {
    required String languageCode,
    required String format,
    required String url,
    String? label,
    bool? defaultSubtitle,
  }) async {
    final response = await _client.put<Map<String, dynamic>>(
      'api/admin/subtitles/$id',
      data: {
        'languageCode': languageCode.trim(),
        if (label != null && label.trim().isNotEmpty) 'label': label.trim(),
        'format': format,
        'url': url.trim(),
        'defaultSubtitle': ?defaultSubtitle,
      },
    );
    return AdminSubtitle.fromJson(_map(response.data));
  }

  Future<void> deleteSubtitle(int id) async {
    await _client.delete<dynamic>('api/admin/subtitles/$id');
  }

  // ---------------------------------------------------------------
  // Imágenes
  // ---------------------------------------------------------------

  Future<List<AdminImage>> images(String ownerType, int ownerId) async {
    final response = await _client.get<List<dynamic>>(
      'api/admin/images',
      queryParameters: {'ownerType': ownerType, 'ownerId': ownerId},
    );
    return asList(response.data)
        .map((item) => AdminImage.fromJson(asMap(item)))
        .toList(growable: false);
  }

  /// Sube una imagen por multipart (POST /api/admin/images).
  Future<AdminImage> uploadImage({
    required String ownerType,
    required int ownerId,
    required String imageType,
    required Uint8List bytes,
    required String filename,
    int? sortOrder,
    String? altText,
  }) async {
    final response = await _client.upload<Map<String, dynamic>>(
      'POST',
      'api/admin/images',
      queryParameters: {
        'ownerType': ownerType,
        'ownerId': ownerId,
        'imageType': imageType,
        'sortOrder': ?sortOrder,
        'altText': ?(altText != null && altText.trim().isNotEmpty
            ? altText.trim()
            : null),
      },
      data: _fileForm(bytes, filename),
    );
    return AdminImage.fromJson(_map(response.data));
  }

  Future<AdminImage> uploadImageBase64({
    required String ownerType,
    required int ownerId,
    required String imageType,
    required String base64Data,
    String? mimeType,
    int? sortOrder,
    String? altText,
  }) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/admin/images/base64',
      data: {
        'ownerType': ownerType,
        'ownerId': ownerId,
        'imageType': imageType,
        'sortOrder': ?sortOrder,
        if (altText != null && altText.trim().isNotEmpty)
          'altText': altText.trim(),
        if (mimeType != null && mimeType.isNotEmpty) 'mimeType': mimeType,
        'data': base64Data,
      },
    );
    return AdminImage.fromJson(_map(response.data));
  }

  Future<AdminImage> replaceImage(
    int id, {
    required Uint8List bytes,
    required String filename,
  }) async {
    final response = await _client.upload<Map<String, dynamic>>(
      'PUT',
      'api/admin/images/$id',
      data: _fileForm(bytes, filename),
    );
    return AdminImage.fromJson(_map(response.data));
  }

  Future<void> deleteImage(int id) async {
    await _client.delete<dynamic>('api/admin/images/$id');
  }

  // ---------------------------------------------------------------
  // Almacenamiento
  // ---------------------------------------------------------------

  Future<List<AdminStorageEntry>> storageEntries({String path = ''}) async {
    final response = await _client.get<List<dynamic>>(
      'api/admin/storage',
      queryParameters: {'path': path},
    );
    return asList(response.data)
        .map((item) => AdminStorageEntry.fromJson(asMap(item)))
        .toList(growable: false);
  }

  Future<AdminStorageEntry> createFolder(String path) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/admin/storage/folders',
      data: {'path': path},
    );
    return AdminStorageEntry.fromJson(_map(response.data));
  }

  Future<AdminStorageUpload> uploadStorageFile({
    required String path,
    required Uint8List bytes,
    required String filename,
    bool overwrite = false,
  }) async {
    final response = await _client.upload<Map<String, dynamic>>(
      'POST',
      'api/admin/storage/upload',
      queryParameters: {'path': path, 'overwrite': overwrite},
      data: _fileForm(bytes, filename),
    );
    return AdminStorageUpload.fromJson(_map(response.data));
  }

  Future<void> deleteStorageEntry(String path) async {
    await _client.delete<dynamic>(
      'api/admin/storage',
      queryParameters: {'path': path},
    );
  }

  FormData _fileForm(Uint8List bytes, String filename) {
    return FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: filename),
    });
  }

  Map<String, dynamic> _map(Object? data) => asMap(data);
}
