import '../../../../../core/network/api_client.dart';
import '../../../../../core/network/api_exception.dart';
import '../../../../../core/utils/json_utils.dart';
import '../../../../../shared/domain/media_enums.dart';
import '../../models/catalog/catalog_models.dart';

class CatalogRemoteDataSource {
  const CatalogRemoteDataSource(this._client);

  final ApiClient _client;

  Future<HomeFeedModel> home({int limit = 12}) async {
    final response = await _client.get<Map<String, dynamic>>(
      'api/home',
      queryParameters: {'limit': limit},
    );

    final data = response.data;
    if (data == null) {
      throw const ApiException('El servidor devolvió una respuesta vacía.');
    }
    return HomeFeedModel.fromJson(data);
  }

  Future<List<MediaSummaryModel>> featured({int limit = 8}) async {
    final response = await _client.get<List<dynamic>>(
      'api/media/featured',
      queryParameters: {'limit': limit},
    );

    return asList(response.data)
        .map((item) => MediaSummaryModel.fromJson(asMap(item)))
        .toList(growable: false);
  }

  Future<PageModel<MediaSummaryModel>> mediaPage({
    String? query,
    MediaFormat? format,
    MediaCategory? category,
    int page = 0,
    int size = 24,
    String sort = 'title,asc',
  }) async {
    final response = await _client.get<Map<String, dynamic>>(
      'api/media',
      queryParameters: {
        'q': query,
        'format': format?.apiValue,
        'category': category?.apiValue,
        'page': page,
        'size': size,
        'sort': sort,
      },
    );

    final data = response.data;
    if (data == null) {
      throw const ApiException('El servidor devolvió una respuesta vacía.');
    }
    return PageModel.fromJson(data, MediaSummaryModel.fromJson);
  }
}
