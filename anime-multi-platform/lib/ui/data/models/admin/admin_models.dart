import '../../../../core/utils/json_utils.dart';
import '../../models/catalog/catalog_models.dart';

class AdminSession {
  const AdminSession({
    required this.id,
    required this.username,
    required this.email,
    required this.displayName,
    required this.roleCode,
    required this.roleName,
    required this.roleLevel,
    required this.permissions,
    required this.mustChangePassword,
    this.lastLoginAt,
  });

  final int id;
  final String username;
  final String email;
  final String displayName;
  final String roleCode;
  final String roleName;
  final int roleLevel;
  final Set<String> permissions;
  final bool mustChangePassword;
  final DateTime? lastLoginAt;

  bool can(String permission) => permissions.contains(permission);

  factory AdminSession.fromJson(Map<String, dynamic> json) {
    return AdminSession(
      id: asIntOrZero(json['id']),
      username: asNonEmptyString(json['username']),
      email: asNonEmptyString(json['email']),
      displayName: asNonEmptyString(
        json['displayName'],
        fallback: 'Administrador',
      ),
      roleCode: asNonEmptyString(json['roleCode']),
      roleName: asNonEmptyString(json['roleName']),
      roleLevel: asIntOrZero(json['roleLevel']),
      permissions: asList(json['permissions'])
          .map((item) => asString(item))
          .whereType<String>()
          .toSet(),
      mustChangePassword: asBool(json['mustChangePassword']),
      lastLoginAt: DateTime.tryParse(asString(json['lastLoginAt']) ?? ''),
    );
  }
}

class AdminBootstrapStatus {
  const AdminBootstrapStatus({
    required this.superAdminExists,
    required this.primaryRegistered,
    required this.primaryRegistrationOpen,
  });

  final bool superAdminExists;
  final bool primaryRegistered;
  final bool primaryRegistrationOpen;

  factory AdminBootstrapStatus.fromJson(Map<String, dynamic> json) {
    return AdminBootstrapStatus(
      superAdminExists: asBool(json['superAdminExists']),
      primaryRegistered: asBool(json['primaryRegistered']),
      primaryRegistrationOpen: asBool(json['primaryRegistrationOpen']),
    );
  }
}

class AdminRole {
  const AdminRole({
    required this.code,
    required this.name,
    required this.level,
    this.description,
  });

  final String code;
  final String name;
  final int level;
  final String? description;

  factory AdminRole.fromJson(Map<String, dynamic> json) {
    return AdminRole(
      code: asNonEmptyString(json['code']),
      name: asNonEmptyString(json['name']),
      level: asIntOrZero(json['level']),
      description: asString(json['description']),
    );
  }
}

class AdminUser {
  const AdminUser({
    required this.id,
    required this.username,
    required this.email,
    required this.displayName,
    required this.roleCode,
    required this.roleName,
    required this.roleLevel,
    required this.active,
    required this.mustChangePassword,
    required this.failedLoginAttempts,
    this.lockedUntil,
    this.lastLoginAt,
    this.createdAt,
  });

  final int id;
  final String username;
  final String email;
  final String displayName;
  final String roleCode;
  final String roleName;
  final int roleLevel;
  final bool active;
  final bool mustChangePassword;
  final int failedLoginAttempts;
  final DateTime? lockedUntil;
  final DateTime? lastLoginAt;
  final DateTime? createdAt;

  factory AdminUser.fromJson(Map<String, dynamic> json) {
    return AdminUser(
      id: asIntOrZero(json['id']),
      username: asNonEmptyString(json['username']),
      email: asNonEmptyString(json['email']),
      displayName: asNonEmptyString(json['displayName']),
      roleCode: asNonEmptyString(json['roleCode']),
      roleName: asNonEmptyString(json['roleName']),
      roleLevel: asIntOrZero(json['roleLevel']),
      active: asBool(json['active']),
      mustChangePassword: asBool(json['mustChangePassword']),
      failedLoginAttempts: asIntOrZero(json['failedLoginAttempts']),
      lockedUntil: DateTime.tryParse(asString(json['lockedUntil']) ?? ''),
      lastLoginAt: DateTime.tryParse(asString(json['lastLoginAt']) ?? ''),
      createdAt: DateTime.tryParse(asString(json['createdAt']) ?? ''),
    );
  }
}

class AdminAuditLog {
  const AdminAuditLog({
    required this.id,
    required this.actorUsername,
    required this.action,
    required this.targetType,
    required this.targetId,
    required this.details,
    required this.ipAddress,
    required this.userAgent,
    this.createdAt,
  });

  final int id;
  final String actorUsername;
  final String action;
  final String targetType;
  final String targetId;
  final String details;
  final String ipAddress;
  final String userAgent;
  final DateTime? createdAt;

  factory AdminAuditLog.fromJson(Map<String, dynamic> json) {
    return AdminAuditLog(
      id: asIntOrZero(json['id']),
      actorUsername: asNonEmptyString(json['actorUsername']),
      action: asNonEmptyString(json['action']),
      targetType: asNonEmptyString(json['targetType']),
      targetId: asNonEmptyString(json['targetId']),
      details: asNonEmptyString(json['details']),
      ipAddress: asNonEmptyString(json['ipAddress']),
      userAgent: asNonEmptyString(json['userAgent']),
      createdAt: DateTime.tryParse(asString(json['createdAt']) ?? ''),
    );
  }
}

class AdminPage<T> {
  const AdminPage({
    required this.content,
    required this.page,
    required this.size,
    required this.totalElements,
    required this.totalPages,
    required this.first,
    required this.last,
  });

  final List<T> content;
  final int page;
  final int size;
  final int totalElements;
  final int totalPages;
  final bool first;
  final bool last;

  bool get hasNext => !last;
  bool get hasPrevious => !first;

  factory AdminPage.fromJson(
    Object? data,
    T Function(Map<String, dynamic>) itemFromJson,
  ) {
    final json = asMap(data);
    final content = asList(json['content'])
        .map((item) => itemFromJson(asMap(item)))
        .toList(growable: false);
    return AdminPage(
      content: content,
      page: asIntOrZero(json['number'] ?? json['page']),
      size: asIntOrZero(json['size']),
      totalElements: asIntOrZero(json['totalElements']),
      totalPages: asIntOrZero(json['totalPages']),
      first: asBool(json['first'], fallback: true),
      last: asBool(json['last'], fallback: true),
    );
  }
}

class AdminImage {
  const AdminImage({
    required this.id,
    required this.imageType,
    required this.url,
    this.width,
    this.height,
    this.altText,
    this.sortOrder,
  });

  final int id;
  final String imageType;
  final String url;
  final int? width;
  final int? height;
  final String? altText;
  final int? sortOrder;

  factory AdminImage.fromJson(Map<String, dynamic> json) {
    return AdminImage(
      id: asIntOrZero(json['id']),
      imageType: asNonEmptyString(json['imageType']),
      url: asNonEmptyString(json['url']),
      width: asInt(json['width']),
      height: asInt(json['height']),
      altText: asString(json['altText']),
      sortOrder: asInt(json['sortOrder']),
    );
  }
}

class AdminGenre {
  const AdminGenre({
    required this.id,
    required this.name,
    required this.slug,
    this.description,
  });

  final int id;
  final String name;
  final String slug;
  final String? description;

  factory AdminGenre.fromJson(Map<String, dynamic> json) {
    return AdminGenre(
      id: asIntOrZero(json['id']),
      name: asNonEmptyString(json['name']),
      slug: asNonEmptyString(json['slug']),
      description: asString(json['description']),
    );
  }
}

class AdminSubtitle {
  const AdminSubtitle({
    required this.id,
    required this.languageCode,
    required this.label,
    required this.format,
    required this.url,
    required this.defaultSubtitle,
  });

  final int id;
  final String languageCode;
  final String label;
  final String format;
  final String url;
  final bool defaultSubtitle;

  factory AdminSubtitle.fromJson(Map<String, dynamic> json) {
    return AdminSubtitle(
      id: asIntOrZero(json['id']),
      languageCode: asNonEmptyString(json['languageCode']),
      label: asNonEmptyString(json['label'], fallback: 'Subtítulos'),
      format: asNonEmptyString(json['format']),
      url: asNonEmptyString(json['url']),
      defaultSubtitle: asBool(json['defaultSubtitle']),
    );
  }
}

class AdminVideoSource {
  const AdminVideoSource({
    required this.id,
    required this.label,
    required this.sourceType,
    required this.primary,
    required this.subtitles,
    this.quality,
    this.audioLanguage,
    this.mimeType,
    this.streamUrl,
    this.durationSeconds,
    this.sizeBytes,
  });

  final int id;
  final String label;
  final String sourceType;
  final String? quality;
  final String? audioLanguage;
  final String? mimeType;
  final bool primary;
  final String? streamUrl;
  final int? durationSeconds;
  final int? sizeBytes;
  final List<AdminSubtitle> subtitles;

  factory AdminVideoSource.fromJson(Map<String, dynamic> json) {
    return AdminVideoSource(
      id: asIntOrZero(json['id']),
      label: asNonEmptyString(json['label'], fallback: 'Fuente'),
      sourceType: asNonEmptyString(json['sourceType']),
      quality: asString(json['quality']),
      audioLanguage: asString(json['audioLanguage']),
      mimeType: asString(json['mimeType']),
      primary: asBool(json['primary']),
      streamUrl: asString(json['streamUrl']),
      durationSeconds: asInt(json['durationSeconds']),
      sizeBytes: asInt(json['sizeBytes']),
      subtitles: asList(json['subtitles'])
          .map((item) => AdminSubtitle.fromJson(asMap(item)))
          .toList(growable: false),
    );
  }
}

class AdminEpisode {
  const AdminEpisode({
    required this.id,
    required this.episodeNumber,
    required this.status,
    required this.videos,
    this.title,
    this.synopsis,
    this.durationSeconds,
    this.airDate,
    this.thumbnailUrl,
  });

  final int id;
  final int episodeNumber;
  final String? title;
  final String? synopsis;
  final int? durationSeconds;
  final String? airDate;
  final String status;
  final String? thumbnailUrl;
  final List<AdminVideoSource> videos;

  factory AdminEpisode.fromJson(Map<String, dynamic> json) {
    return AdminEpisode(
      id: asIntOrZero(json['id']),
      episodeNumber: asIntOrZero(json['episodeNumber']),
      title: asString(json['title']),
      synopsis: asString(json['synopsis']),
      durationSeconds: asInt(json['durationSeconds']),
      airDate: asString(json['airDate']),
      status: asNonEmptyString(json['status'], fallback: 'ACTIVE'),
      thumbnailUrl: asString(json['thumbnailUrl']),
      videos: asList(json['videos'])
          .map((item) => AdminVideoSource.fromJson(asMap(item)))
          .toList(growable: false),
    );
  }
}

class AdminEpisodeSummary {
  const AdminEpisodeSummary({
    required this.id,
    required this.episodeNumber,
    required this.status,
    required this.videoCount,
    this.title,
    this.durationSeconds,
    this.airDate,
    this.thumbnailUrl,
  });

  final int id;
  final int episodeNumber;
  final String? title;
  final int? durationSeconds;
  final String? airDate;
  final String status;
  final String? thumbnailUrl;
  final int videoCount;

  factory AdminEpisodeSummary.fromJson(Map<String, dynamic> json) {
    return AdminEpisodeSummary(
      id: asIntOrZero(json['id']),
      episodeNumber: asIntOrZero(json['episodeNumber']),
      title: asString(json['title']),
      durationSeconds: asInt(json['durationSeconds']),
      airDate: asString(json['airDate']),
      status: asNonEmptyString(json['status'], fallback: 'ACTIVE'),
      thumbnailUrl: asString(json['thumbnailUrl']),
      videoCount: asIntOrZero(json['videoCount']),
    );
  }
}

class AdminSeason {
  const AdminSeason({
    required this.id,
    required this.seasonNumber,
    required this.episodeCount,
    required this.episodes,
    this.title,
    this.synopsis,
    this.releaseYear,
    this.posterUrl,
    this.backdropUrl,
  });

  final int id;
  final int seasonNumber;
  final String? title;
  final String? synopsis;
  final int? releaseYear;
  final String? posterUrl;
  final String? backdropUrl;
  final int episodeCount;
  final List<AdminEpisode> episodes;

  factory AdminSeason.fromJson(Map<String, dynamic> json) {
    return AdminSeason(
      id: asIntOrZero(json['id']),
      seasonNumber: asIntOrZero(json['seasonNumber']),
      title: asString(json['title']),
      synopsis: asString(json['synopsis']),
      releaseYear: asInt(json['releaseYear']),
      posterUrl: asString(json['posterUrl']),
      backdropUrl: asString(json['backdropUrl']),
      episodeCount: asIntOrZero(json['episodeCount']),
      episodes: asList(json['episodes'])
          .map((item) => AdminEpisode.fromJson(asMap(item)))
          .toList(growable: false),
    );
  }
}

class AdminMediaDetail {
  const AdminMediaDetail({
    required this.id,
    required this.title,
    required this.slug,
    required this.category,
    required this.format,
    required this.status,
    required this.featured,
    required this.gallery,
    required this.genres,
    required this.seasons,
    required this.videos,
    required this.seasonCount,
    required this.episodeCount,
    this.originalTitle,
    this.demographic,
    this.synopsis,
    this.releaseYear,
    this.endYear,
    this.minAge,
    this.durationMinutes,
    this.episodeDurationMinutes,
    this.country,
    this.studio,
    this.trailerUrl,
    this.posterUrl,
    this.backdropUrl,
  });

  final int id;
  final String title;
  final String? originalTitle;
  final String slug;
  final String category;
  final String format;
  final String? demographic;
  final String? synopsis;
  final int? releaseYear;
  final int? endYear;
  final String status;
  final int? minAge;
  final int? durationMinutes;
  final int? episodeDurationMinutes;
  final String? country;
  final String? studio;
  final String? trailerUrl;
  final bool featured;
  final String? posterUrl;
  final String? backdropUrl;
  final List<AdminImage> gallery;
  final List<AdminGenre> genres;
  final List<AdminSeason> seasons;
  final List<AdminVideoSource> videos;
  final int seasonCount;
  final int episodeCount;

  factory AdminMediaDetail.fromJson(Map<String, dynamic> json) {
    return AdminMediaDetail(
      id: asIntOrZero(json['id']),
      title: asNonEmptyString(json['title'], fallback: 'Sin título'),
      originalTitle: asString(json['originalTitle']),
      slug: asNonEmptyString(json['slug']),
      category: asNonEmptyString(json['category'], fallback: 'ANIME'),
      format: asNonEmptyString(json['format'], fallback: 'SERIES'),
      demographic: asString(json['demographic']),
      synopsis: asString(json['synopsis']),
      releaseYear: asInt(json['releaseYear']),
      endYear: asInt(json['endYear']),
      status: asNonEmptyString(json['status'], fallback: 'FINISHED'),
      minAge: asInt(json['minAge']),
      durationMinutes: asInt(json['durationMinutes']),
      episodeDurationMinutes: asInt(json['episodeDurationMinutes']),
      country: asString(json['country']),
      studio: asString(json['studio']),
      trailerUrl: asString(json['trailerUrl']),
      featured: asBool(json['featured']),
      posterUrl: asString(json['posterUrl']),
      backdropUrl: asString(json['backdropUrl']),
      gallery: asList(json['gallery'])
          .map((item) => AdminImage.fromJson(asMap(item)))
          .toList(growable: false),
      genres: asList(json['genres'])
          .map((item) => AdminGenre.fromJson(asMap(item)))
          .toList(growable: false),
      seasons: asList(json['seasons'])
          .map((item) => AdminSeason.fromJson(asMap(item)))
          .toList(growable: false),
      videos: asList(json['videos'])
          .map((item) => AdminVideoSource.fromJson(asMap(item)))
          .toList(growable: false),
      seasonCount: asIntOrZero(json['seasonCount']),
      episodeCount: asIntOrZero(json['episodeCount']),
    );
  }

  List<int> get genreIds =>
      genres.map((genre) => genre.id).toList(growable: false);
}

class AdminStorageEntry {
  const AdminStorageEntry({
    required this.name,
    required this.path,
    required this.directory,
    required this.size,
    this.modifiedAt,
  });

  final String name;
  final String path;
  final bool directory;
  final int size;
  final DateTime? modifiedAt;

  factory AdminStorageEntry.fromJson(Map<String, dynamic> json) {
    return AdminStorageEntry(
      name: asNonEmptyString(json['name']),
      path: asNonEmptyString(json['path']),
      directory: asBool(json['directory']),
      size: asIntOrZero(json['size']),
      modifiedAt: DateTime.tryParse(asString(json['modifiedAt']) ?? ''),
    );
  }
}

class AdminStorageUpload {
  const AdminStorageUpload({
    required this.name,
    required this.path,
    required this.size,
    required this.mimeType,
  });

  final String name;
  final String path;
  final int size;
  final String mimeType;

  factory AdminStorageUpload.fromJson(Map<String, dynamic> json) {
    return AdminStorageUpload(
      name: asNonEmptyString(json['name']),
      path: asNonEmptyString(json['path']),
      size: asIntOrZero(json['size']),
      mimeType: asNonEmptyString(json['mimeType']),
    );
  }
}

/// Media resumida reutilizada en listados de administración.
typedef AdminMediaSummary = MediaSummaryModel;

class AdminOneTimePassword {
  const AdminOneTimePassword({required this.admin, required this.password});

  final AdminUser admin;
  final String password;

  factory AdminOneTimePassword.fromJson(Map<String, dynamic> json) {
    return AdminOneTimePassword(
      admin: AdminUser.fromJson(asMap(json['admin'])),
      password: asNonEmptyString(json['password']),
    );
  }
}

const adminAccountStatusValues = ['ACTIVE', 'SUSPENDED', 'DELETED'];

class AdminAccountSummary {
  const AdminAccountSummary({
    required this.id,
    required this.email,
    required this.status,
    required this.emailVerified,
    required this.mustChangePassword,
    this.accountName,
    this.lastLoginAt,
    this.createdAt,
  });

  final int id;
  final String email;
  final String? accountName;
  final String status;
  final bool emailVerified;
  final bool mustChangePassword;
  final DateTime? lastLoginAt;
  final DateTime? createdAt;

  String get displayName {
    final trimmed = accountName?.trim();
    return trimmed == null || trimmed.isEmpty ? email : trimmed;
  }

  factory AdminAccountSummary.fromJson(Map<String, dynamic> json) {
    return AdminAccountSummary(
      id: asIntOrZero(json['id']),
      email: asNonEmptyString(json['email']),
      accountName: asString(json['accountName']),
      status: asNonEmptyString(json['status'], fallback: 'ACTIVE'),
      emailVerified: asBool(json['emailVerified']),
      mustChangePassword: asBool(json['mustChangePassword']),
      lastLoginAt: DateTime.tryParse(asString(json['lastLoginAt']) ?? ''),
      createdAt: DateTime.tryParse(asString(json['createdAt']) ?? ''),
    );
  }
}

class AdminProfile {
  const AdminProfile({
    required this.id,
    required this.name,
    required this.kids,
    required this.language,
    this.maxAge,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final String name;
  final bool kids;
  final int? maxAge;
  final String language;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory AdminProfile.fromJson(Map<String, dynamic> json) {
    return AdminProfile(
      id: asIntOrZero(json['id']),
      name: asNonEmptyString(json['name']),
      kids: asBool(json['kids']),
      maxAge: asInt(json['maxAge']),
      language: asNonEmptyString(json['language'], fallback: 'es'),
      createdAt: DateTime.tryParse(asString(json['createdAt']) ?? ''),
      updatedAt: DateTime.tryParse(asString(json['updatedAt']) ?? ''),
    );
  }
}

class AdminAccountDetail {
  const AdminAccountDetail({
    required this.id,
    required this.email,
    required this.status,
    required this.emailVerified,
    required this.mustChangePassword,
    required this.profiles,
    this.accountName,
    this.emailVerifiedAt,
    this.passwordChangedAt,
    this.lastLoginAt,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final String email;
  final String? accountName;
  final String status;
  final bool emailVerified;
  final DateTime? emailVerifiedAt;
  final bool mustChangePassword;
  final DateTime? passwordChangedAt;
  final DateTime? lastLoginAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final List<AdminProfile> profiles;

  factory AdminAccountDetail.fromJson(Map<String, dynamic> json) {
    return AdminAccountDetail(
      id: asIntOrZero(json['id']),
      email: asNonEmptyString(json['email']),
      accountName: asString(json['accountName']),
      status: asNonEmptyString(json['status'], fallback: 'ACTIVE'),
      emailVerified: asBool(json['emailVerified']),
      emailVerifiedAt: DateTime.tryParse(
        asString(json['emailVerifiedAt']) ?? '',
      ),
      mustChangePassword: asBool(json['mustChangePassword']),
      passwordChangedAt: DateTime.tryParse(
        asString(json['passwordChangedAt']) ?? '',
      ),
      lastLoginAt: DateTime.tryParse(asString(json['lastLoginAt']) ?? ''),
      createdAt: DateTime.tryParse(asString(json['createdAt']) ?? ''),
      updatedAt: DateTime.tryParse(asString(json['updatedAt']) ?? ''),
      profiles: asList(json['profiles'])
          .map((item) => AdminProfile.fromJson(asMap(item)))
          .toList(growable: false),
    );
  }
}

class AdminAccountPasswordReset {
  const AdminAccountPasswordReset({
    required this.account,
    required this.mode,
    this.password,
  });

  final AdminAccountDetail account;
  final String? password;
  final String mode;

  factory AdminAccountPasswordReset.fromJson(Map<String, dynamic> json) {
    return AdminAccountPasswordReset(
      account: AdminAccountDetail.fromJson(asMap(json['account'])),
      password: asString(json['password']),
      mode: asNonEmptyString(json['mode'], fallback: 'GENERATED'),
    );
  }
}
