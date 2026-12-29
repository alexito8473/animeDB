import '../../../../../shared/domain/media_enums.dart';
import '../../entities/media/home_feed.dart';
import '../../entities/media/media_summary.dart';

abstract interface class CatalogRepository {
  Future<HomeFeed> home({int limit = 12});

  Future<List<MediaSummary>> featured({int limit = 8});

  Future<MediaPage> mediaPage({
    String? query,
    MediaFormat? format,
    MediaCategory? category,
    int page = 0,
    int size = 24,
    String sort = 'title,asc',
  });
}
