import '../../../../../core/config/app_config.dart';
import '../../../../../shared/domain/media_enums.dart';
import '../../../domain/entities/media/home_feed.dart';
import '../../../domain/entities/media/media_summary.dart';
import '../../../domain/repositories/catalog/catalog_repository.dart';
import '../../datasources/catalog/catalog_remote_data_source.dart';
import '../../models/catalog/catalog_models.dart';

class CatalogRepositoryImpl implements CatalogRepository {
  const CatalogRepositoryImpl(this._remoteDataSource, this._config);

  final CatalogRemoteDataSource _remoteDataSource;
  final AppConfig _config;

  @override
  Future<HomeFeed> home({int limit = 12}) async {
    final model = await _remoteDataSource.home(limit: limit);
    return model.toEntity(_config.resolveUrl);
  }

  @override
  Future<List<MediaSummary>> featured({int limit = 8}) async {
    final models = await _remoteDataSource.featured(limit: limit);
    return models.map(_toEntity).toList(growable: false);
  }

  @override
  Future<MediaPage> mediaPage({
    String? query,
    MediaFormat? format,
    MediaCategory? category,
    int page = 0,
    int size = 24,
    String sort = 'title,asc',
  }) async {
    final result = await _remoteDataSource.mediaPage(
      query: query,
      format: format,
      category: category,
      page: page,
      size: size,
      sort: sort,
    );

    return MediaPage(
      items: result.content.map(_toEntity).toList(growable: false),
      page: result.number,
      totalPages: result.totalPages,
      totalElements: result.totalElements,
    );
  }

  MediaSummary _toEntity(MediaSummaryModel model) {
    return MediaSummary(
      id: model.id,
      title: model.title,
      slug: model.slug,
      category: model.category,
      format: model.format,
      status: model.status,
      featured: model.featured,
      releaseYear: model.releaseYear,
      minAge: model.minAge,
      durationMinutes: model.durationMinutes,
      episodeDurationMinutes: model.episodeDurationMinutes,
      posterUrl: _config.resolveUrl(model.posterUrl),
      backdropUrl: _config.resolveUrl(model.backdropUrl),
    );
  }
}
