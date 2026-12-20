import 'package:anime_multi_platform/core/utils/error_messages.dart';
import 'package:anime_multi_platform/shared/domain/media_enums.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_featured_media.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_media_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'home_event.dart';
import 'home_state.dart';

class HomeBloc extends Bloc<HomeEvent, HomeState> {
  HomeBloc({required this.getFeaturedMedia, required this.getMediaPage})
    : super(const HomeState.initial()) {
    on<HomeStarted>(_onLoad);
    on<HomeRefreshed>(_onLoad);
  }

  final GetFeaturedMedia getFeaturedMedia;
  final GetMediaPage getMediaPage;

  Future<void> _onLoad(HomeEvent event, Emitter<HomeState> emit) async {
    emit(const HomeState.loading());

    try {
      final featuredFuture = getFeaturedMedia(limit: 6);
      final seriesFuture = getMediaPage(
        format: MediaFormat.series,
        size: 14,
        sort: 'title,asc',
      );
      final moviesFuture = getMediaPage(
        format: MediaFormat.movie,
        size: 14,
        sort: 'title,asc',
      );

      final featured = await featuredFuture;
      final series = await seriesFuture;
      final movies = await moviesFuture;

      emit(
        HomeState.success(
          featured: featured,
          series: series.items,
          movies: movies.items,
        ),
      );
    } catch (error) {
      emit(HomeState.failure(messageFromError(error)));
    }
  }
}
