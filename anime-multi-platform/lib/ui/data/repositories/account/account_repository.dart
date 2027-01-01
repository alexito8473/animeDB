import '../../../../core/config/app_config.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/utils/json_utils.dart';
import '../../models/account/account_models.dart';
import '../../models/catalog/catalog_models.dart';
import '../../models/qr/qr_login_models.dart';

/// Cuenta pública y biblioteca personal.
///
/// El backend mantiene la sesión en una cookie HttpOnly; este repositorio solo
/// traduce los endpoints a objetos tipados y resuelve las URLs de las imágenes.
class AccountRepository {
  const AccountRepository(this._client, this._config);

  final ApiClient _client;
  final AppConfig _config;

  // ---------------------------------------------------------------
  // Sesión
  // ---------------------------------------------------------------

  Future<AccountSession> register({
    required String email,
    required String password,
    String? name,
    bool rememberMe = true,
  }) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/account/auth/register',
      data: {
        'email': email.trim(),
        'password': password,
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        'rememberMe': rememberMe,
      },
    );
    return AccountSession.fromJson(_requiredData(response.data));
  }

  Future<AccountSession> login({
    required String email,
    required String password,
    bool rememberMe = true,
  }) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/account/auth/login',
      data: {
        'email': email.trim(),
        'password': password,
        'rememberMe': rememberMe,
      },
    );
    return AccountSession.fromJson(_requiredData(response.data));
  }

  /// Genera un QR temporal para iniciar sesión en este dispositivo.
  Future<QrLoginTicket> startQrLogin({bool rememberMe = true}) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/account/auth/qr/start',
      data: {'rememberMe': rememberMe},
    );
    return QrLoginTicket.fromJson(_requiredData(response.data));
  }

  /// Consulta el estado del QR. Al confirmarse devuelve la sesión creada en
  /// este dispositivo; el backend invalida el ticket tras entregarla.
  Future<QrLoginPollResponse<AccountSession>> pollQrLogin(
    QrLoginTicket ticket,
  ) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/account/auth/qr/poll',
      data: {'ticket': ticket.ticket, 'claimToken': ticket.claimToken},
    );
    final data = _requiredData(response.data);
    final sessionData = data['session'];
    return QrLoginPollResponse<AccountSession>(
      status: QrLoginStatus.fromWire(data['status']) ?? QrLoginStatus.expired,
      session: sessionData is Map
          ? AccountSession.fromJson(_requiredData(sessionData))
          : null,
      expiresAt: DateTime.tryParse(asString(data['expiresAt']) ?? ''),
    );
  }

  /// Autoriza desde la sesión activa el QR de otro dispositivo.
  Future<void> approveQrLogin(String qrData) async {
    await _client.post<Map<String, dynamic>>(
      'api/account/auth/qr/approve',
      data: {'qr': qrData.trim()},
    );
  }

  Future<AccountSession?> me() async {
    try {
      final response = await _client.get<Map<String, dynamic>>(
        'api/account/auth/me',
      );
      return AccountSession.fromJson(_requiredData(response.data));
    } catch (_) {
      return null;
    }
  }

  Future<AccountSession> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final response = await _client.post<Map<String, dynamic>>(
      'api/account/auth/change-password',
      data: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
    );
    return AccountSession.fromJson(_requiredData(response.data));
  }

  Future<void> logout() async {
    try {
      await _client.post<dynamic>('api/account/auth/logout');
    } finally {
      await _client.clearSessionClient();
    }
  }

  // ---------------------------------------------------------------
  // Estado por título
  // ---------------------------------------------------------------

  Future<MediaUserState> mediaState(String slug) async {
    final response = await _client.get<Map<String, dynamic>>(
      'api/account/media/${Uri.encodeComponent(slug)}/state',
    );
    return MediaUserState.fromJson(_requiredData(response.data));
  }

  Future<MediaUserState> setFavorite(String slug, bool favorite) async {
    return _mediaMutation(
      'api/account/media/${Uri.encodeComponent(slug)}/favorite',
      {'favorite': favorite},
    );
  }

  Future<MediaUserState> setRating(String slug, int? rating) async {
    return _mediaMutation(
      'api/account/media/${Uri.encodeComponent(slug)}/rating',
      {'rating': rating},
    );
  }

  Future<MediaUserState> setWatched(String slug, bool watched) async {
    return _mediaMutation(
      'api/account/media/${Uri.encodeComponent(slug)}/watched',
      {'watched': watched},
    );
  }

  Future<MediaUserState> setSeasonWatched(
    String slug,
    int seasonNumber,
    bool watched,
  ) async {
    return _mediaMutation(
      'api/account/media/${Uri.encodeComponent(slug)}/seasons/$seasonNumber/watched',
      {'watched': watched},
    );
  }

  Future<MediaUserState> setEpisodeWatched(int episodeId, bool watched) async {
    return _mediaMutation('api/account/episodes/$episodeId/watched', {
      'watched': watched,
    });
  }

  Future<MediaUserState> setEpisodeRating(int episodeId, int? rating) async {
    return _mediaMutation('api/account/episodes/$episodeId/rating', {
      'rating': rating,
    });
  }

  Future<MediaUserState> saveProgress({
    int? mediaId,
    int? episodeId,
    required int positionSeconds,
    int? durationSeconds,
    bool completed = false,
  }) async {
    return _mediaMutation('api/account/progress', {
      'mediaId': ?mediaId,
      'episodeId': ?episodeId,
      'positionSeconds': positionSeconds < 0 ? 0 : positionSeconds,
      if (durationSeconds != null && durationSeconds > 0)
        'durationSeconds': durationSeconds,
      'completed': completed,
    });
  }

  Future<MediaUserState> _mediaMutation(
    String path,
    Map<String, dynamic> body,
  ) async {
    final response = await _client.put<Map<String, dynamic>>(path, data: body);
    return MediaUserState.fromJson(_requiredData(response.data));
  }

  // ---------------------------------------------------------------
  // Panel del usuario
  // ---------------------------------------------------------------

  Future<AccountSummary> summary() async {
    final response = await _client.get<Map<String, dynamic>>(
      'api/account/summary',
    );
    return AccountSummary.fromJson(_requiredData(response.data));
  }

  Future<List<MediaSummaryModel>> favorites() async {
    final response = await _client.get<List<dynamic>>('api/account/favorites');
    return asList(response.data)
        .map((item) => MediaSummaryModel.fromJson(asMap(item)))
        .toList(growable: false);
  }

  Future<List<RatedMedia>> ratings() async {
    final response = await _client.get<List<dynamic>>('api/account/ratings');
    return asList(response.data)
        .map((item) => RatedMedia.fromJson(asMap(item)))
        .toList(growable: false);
  }

  Future<List<WatchProgress>> continueWatching({int limit = 12}) async {
    final response = await _client.get<List<dynamic>>(
      'api/account/continue-watching',
      queryParameters: {'limit': limit},
    );
    return _progressList(response.data);
  }

  Future<List<WatchProgress>> history({int limit = 50}) async {
    final response = await _client.get<List<dynamic>>(
      'api/account/history',
      queryParameters: {'limit': limit},
    );
    return _progressList(response.data);
  }

  Future<List<Recommendation>> recommendations({int limit = 18}) async {
    final response = await _client.get<List<dynamic>>(
      'api/account/recommendations',
      queryParameters: {'limit': limit},
    );
    return asList(response.data)
        .map((item) => Recommendation.fromJson(asMap(item)))
        .toList(growable: false);
  }

  List<WatchProgress> _progressList(Object? data) {
    return asList(data)
        .map(
          (item) => WatchProgress.fromJson(
            asMap(item),
            (value) => _config.resolveUrl(value),
          ),
        )
        .toList(growable: false);
  }

  Map<String, dynamic> _requiredData(Object? data) {
    if (data is Map<String, dynamic>) {
      return data;
    }
    if (data is Map) {
      return data.map((key, value) => MapEntry(key.toString(), value));
    }
    return const {};
  }
}
