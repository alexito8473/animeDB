import 'package:anime_multi_platform/ui/domain/entities/media/media_detail.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/season.dart';

abstract interface class MediaDetailRepository {
  Future<MediaDetail> detail(String slug);

  Future<Season> season(String slug, int seasonNumber);
}
