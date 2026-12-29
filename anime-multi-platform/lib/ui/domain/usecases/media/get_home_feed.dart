import '../../entities/media/home_feed.dart';
import '../../repositories/catalog/catalog_repository.dart';

class GetHomeFeed {
  const GetHomeFeed(this._repository);

  final CatalogRepository _repository;

  Future<HomeFeed> call({int limit = 12}) {
    return _repository.home(limit: limit);
  }
}
