import 'package:anime_multi_platform/ui/data/datasources/media/media_detail_remote_data_source.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/media_detail.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/season.dart';
import 'package:anime_multi_platform/ui/domain/repositories/media/media_detail_repository.dart';

import '../../../../core/config/app_config.dart';

class MediaDetailRepositoryImpl implements MediaDetailRepository {
  const MediaDetailRepositoryImpl(this._remoteDataSource, this._config);

  final MediaDetailRemoteDataSource _remoteDataSource;
  final AppConfig _config;

  @override
  Future<MediaDetail> detail(String slug) async {
    final model = await _remoteDataSource.detail(slug);
    return model.toEntity(_config.resolveUrl);
  }

  @override
  Future<Season> season(String slug, int seasonNumber) async {
    final model = await _remoteDataSource.season(slug, seasonNumber);
    return model.toEntity(_config.resolveUrl);
  }
}
