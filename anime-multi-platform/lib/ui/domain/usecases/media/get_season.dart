import 'package:anime_multi_platform/ui/domain/entities/media/season.dart';
import 'package:anime_multi_platform/ui/domain/repositories/media/media_detail_repository.dart';

class GetSeason {
  const GetSeason(this._repository);

  final MediaDetailRepository _repository;

  Future<Season> call(String slug, int seasonNumber) {
    return _repository.season(slug, seasonNumber);
  }
}
