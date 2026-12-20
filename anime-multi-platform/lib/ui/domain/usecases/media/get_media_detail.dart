import 'package:anime_multi_platform/ui/domain/entities/media/media_detail.dart';
import 'package:anime_multi_platform/ui/domain/repositories/media/media_detail_repository.dart';

class GetMediaDetail {
  const GetMediaDetail(this._repository);

  final MediaDetailRepository _repository;

  Future<MediaDetail> call(String slug) => _repository.detail(slug);
}
