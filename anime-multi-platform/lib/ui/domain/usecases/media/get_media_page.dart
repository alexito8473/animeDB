import '../../../../../shared/domain/media_enums.dart';
import '../../entities/media/media_summary.dart';
import '../../repositories/catalog/catalog_repository.dart';

class GetMediaPage {
  const GetMediaPage(this._repository);

  final CatalogRepository _repository;

  Future<MediaPage> call({
    String? query,
    MediaFormat? format,
    MediaCategory? category,
    int page = 0,
    int size = 24,
    String sort = 'title,asc',
  }) {
    return _repository.mediaPage(
      query: query,
      format: format,
      category: category,
      page: page,
      size: size,
      sort: sort,
    );
  }
}
