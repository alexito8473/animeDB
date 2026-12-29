import 'package:anime_multi_platform/core/utils/error_messages.dart';
import 'package:anime_multi_platform/shared/domain/media_enums.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/home_feed.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/media_summary.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_featured_media.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_home_feed.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_media_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'home_event.dart';
import 'home_state.dart';

class HomeBloc extends Bloc<HomeEvent, HomeState> {
  HomeBloc({
    required this.getFeaturedMedia,
    required this.getMediaPage,
    required this.getHomeFeed,
  }) : super(const HomeState.initial()) {
    on<HomeStarted>(_onLoad);
    on<HomeRefreshed>(_onLoad);
  }

  final GetFeaturedMedia getFeaturedMedia;
  final GetMediaPage getMediaPage;
  final GetHomeFeed getHomeFeed;

  Future<void> _onLoad(HomeEvent event, Emitter<HomeState> emit) async {
    emit(const HomeState.loading());

    try {
      final results = await Future.wait<Object>([
        getFeaturedMedia(limit: 6),
        getHomeFeed(limit: 12),
        getMediaPage(
          category: MediaCategory.anime,
          size: 14,
          sort: 'title,asc',
        ),
        getMediaPage(format: MediaFormat.series, size: 14, sort: 'title,asc'),
        getMediaPage(format: MediaFormat.movie, size: 14, sort: 'title,asc'),
      ]);

      emit(
        HomeState.success(
          featured: results[0] as List<MediaSummary>,
          feed: results[1] as HomeFeed,
          anime: (results[2] as MediaPage).items,
          series: (results[3] as MediaPage).items,
          movies: (results[4] as MediaPage).items,
        ),
      );
    } catch (error) {
      emit(HomeState.failure(messageFromError(error)));
    }
  }
}
