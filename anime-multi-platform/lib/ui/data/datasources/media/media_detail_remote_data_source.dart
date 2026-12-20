import 'package:anime_multi_platform/ui/data/models/media/media_detail_models.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';

class MediaDetailRemoteDataSource {
  const MediaDetailRemoteDataSource(this._client);

  final ApiClient _client;

  Future<MediaDetailModel> detail(String slug) async {
    final encodedSlug = Uri.encodeComponent(slug);
    final response = await _client.get<Map<String, dynamic>>(
      'api/media/$encodedSlug',
    );
    final data = response.data;
    if (data == null) {
      throw const ApiException('El servidor devolvió una respuesta vacía.');
    }
    return MediaDetailModel.fromJson(data);
  }

  Future<SeasonModel> season(String slug, int seasonNumber) async {
    final encodedSlug = Uri.encodeComponent(slug);
    final response = await _client.get<Map<String, dynamic>>(
      'api/media/$encodedSlug/seasons/$seasonNumber',
    );
    final data = response.data;
    if (data == null) {
      throw const ApiException('El servidor devolvió una respuesta vacía.');
    }
    return SeasonModel.fromJson(data);
  }
}
