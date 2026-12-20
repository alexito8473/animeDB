import '../../entities/media/media_summary.dart';
import '../../repositories/catalog/catalog_repository.dart';

class GetFeaturedMedia {
  const GetFeaturedMedia(this._repository);

  final CatalogRepository _repository;

  Future<List<MediaSummary>> call({int limit = 8}) {
    return _repository.featured(limit: limit);
  }
}
