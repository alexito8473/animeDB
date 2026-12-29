import 'package:anime_multi_platform/ui/domain/usecases/media/get_media_detail.dart';
import 'package:anime_multi_platform/ui/domain/usecases/media/get_season.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/media/media_detail_bloc.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/media/media_detail_event.dart';
import 'package:anime_multi_platform/ui/presentation/screen/media/media_detail_screen.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

class MediaDetailPage extends StatelessWidget {
  const MediaDetailPage({
    super.key,
    required this.slug,
    this.initialSeasonNumber,
    this.initialEpisodeNumber,
  });

  final String slug;
  final int? initialSeasonNumber;
  final int? initialEpisodeNumber;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          MediaDetailBloc(
            getMediaDetail: context.read<GetMediaDetail>(),
            getSeason: context.read<GetSeason>(),
          )..add(
            MediaDetailStarted(
              slug,
              seasonNumber: initialSeasonNumber,
              episodeNumber: initialEpisodeNumber,
            ),
          ),
      child: const MediaDetailScreen(),
    );
  }
}
