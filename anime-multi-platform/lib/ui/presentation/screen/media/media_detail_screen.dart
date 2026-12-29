import 'dart:async';

import 'package:anime_multi_platform/app/account/account_controller.dart';
import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/core/utils/error_messages.dart';
import 'package:anime_multi_platform/shared/widgets/app_state_views.dart';
import 'package:anime_multi_platform/shared/widgets/poster_image.dart';
import 'package:anime_multi_platform/ui/data/models/account/account_models.dart';
import 'package:anime_multi_platform/ui/data/repositories/account/account_repository.dart';
import 'package:anime_multi_platform/ui/domain/entities/media/season.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/media/media_detail_bloc.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/media/media_detail_event.dart';
import 'package:anime_multi_platform/ui/presentation/bloc/media/media_detail_state.dart';
import 'package:anime_multi_platform/ui/presentation/widgets/media/episode_tile.dart';
import 'package:anime_multi_platform/ui/presentation/widgets/media/media_detail_header.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class MediaDetailScreen extends StatelessWidget {
  const MediaDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MediaDetailBloc, MediaDetailState>(
      builder: (context, state) {
        return Scaffold(
          backgroundColor: context.palette.background,
          body: switch (state.status) {
            MediaDetailStatus.initial || MediaDetailStatus.loading =>
              const _DetailShell(child: AppLoadingView()),
            MediaDetailStatus.failure => _DetailShell(
              child: AppErrorView(
                message: state.error ?? 'No se pudo cargar el título.',
                onRetry: () => context.read<MediaDetailBloc>().add(
                  const MediaDetailRetry(),
                ),
              ),
            ),
            MediaDetailStatus.success => _DetailAccountHost(state: state),
          },
        );
      },
    );
  }
}

class _DetailShell extends StatelessWidget {
  const _DetailShell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
              child: IconButton(
                onPressed: () => _goBack(context),
                tooltip: 'Volver',
                icon: const Icon(Icons.arrow_back),
              ),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _DetailAccountData {
  const _DetailAccountData({
    required this.slug,
    required this.authenticated,
    required this.userState,
    required this.busy,
    required this.toggleFavorite,
    required this.toggleWatched,
    required this.setRating,
    required this.toggleSeasonWatched,
    required this.toggleEpisodeWatched,
    required this.setEpisodeRating,
  });

  final String slug;
  final bool authenticated;
  final MediaUserState? userState;
  final bool busy;
  final VoidCallback toggleFavorite;
  final VoidCallback toggleWatched;
  final ValueChanged<int?> setRating;
  final ValueChanged<int> toggleSeasonWatched;
  final ValueChanged<int> toggleEpisodeWatched;
  final void Function(int episodeId, int? rating) setEpisodeRating;
}

class _DetailAccountScope extends InheritedWidget {
  const _DetailAccountScope({required this.data, required super.child});

  final _DetailAccountData data;

  static _DetailAccountData? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_DetailAccountScope>()
        ?.data;
  }

  @override
  bool updateShouldNotify(_DetailAccountScope oldWidget) {
    return oldWidget.data != data;
  }
}

/// Carga el estado de la cuenta para el título y expone las acciones sociales.
class _DetailAccountHost extends StatefulWidget {
  const _DetailAccountHost({required this.state});

  final MediaDetailState state;

  @override
  State<_DetailAccountHost> createState() => _DetailAccountHostState();
}

class _DetailAccountHostState extends State<_DetailAccountHost> {
  AccountController? _account;
  AccountRepository? _repository;
  MediaUserState? _userState;
  bool _busy = false;
  bool _wasAuthenticated = false;
  bool _loading = false;

  String get _slug => widget.state.detail!.slug;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final account = context.read<AccountController>();
    if (!identical(account, _account)) {
      _account?.removeListener(_onAccountChanged);
      _account = account..addListener(_onAccountChanged);
      _repository = context.read<AccountRepository>();
      _wasAuthenticated = account.isAuthenticated;
      if (_wasAuthenticated) {
        unawaited(_loadState());
      }
    }
  }

  @override
  void dispose() {
    _account?.removeListener(_onAccountChanged);
    super.dispose();
  }

  void _onAccountChanged() {
    if (!mounted) {
      return;
    }
    final authenticated = _account?.isAuthenticated ?? false;
    if (authenticated == _wasAuthenticated) {
      return;
    }
    _wasAuthenticated = authenticated;
    if (authenticated) {
      unawaited(_loadState());
    } else {
      setState(() => _userState = null);
    }
  }

  Future<void> _loadState() async {
    final account = _account;
    final repository = _repository;
    if (account == null || repository == null || !account.isAuthenticated) {
      return;
    }
    if (_loading) {
      return;
    }
    _loading = true;
    try {
      final state = await repository.mediaState(_slug);
      if (!mounted) {
        return;
      }
      setState(() => _userState = state);
    } catch (_) {
      // La ficha sigue siendo visible aunque falle la carga del estado.
    } finally {
      _loading = false;
    }
  }

  Future<void> _mutate(Future<MediaUserState> Function() action) async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final state = await action();
      if (!mounted) {
        return;
      }
      setState(() {
        _userState = state;
        _busy = false;
      });
      _account?.markLibraryChanged();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _busy = false);
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(messageFromError(error))));
    }
  }

  void _toggleFavorite() {
    final repository = _repository;
    final state = _userState;
    if (repository == null || state == null) {
      return;
    }
    unawaited(_mutate(() => repository.setFavorite(_slug, !state.favorite)));
  }

  void _toggleWatched() {
    final repository = _repository;
    final state = _userState;
    if (repository == null || state == null) {
      return;
    }
    unawaited(_mutate(() => repository.setWatched(_slug, !state.watched)));
  }

  void _setRating(int? rating) {
    final repository = _repository;
    final state = _userState;
    if (repository == null || state == null) {
      return;
    }
    final next = rating != null && state.rating == rating ? null : rating;
    unawaited(_mutate(() => repository.setRating(_slug, next)));
  }

  void _toggleSeasonWatched(int seasonNumber) {
    final repository = _repository;
    final state = _userState;
    if (repository == null || state == null) {
      return;
    }
    final watched = state.seasonWatched(seasonNumber);
    unawaited(
      _mutate(() => repository.setSeasonWatched(_slug, seasonNumber, !watched)),
    );
  }

  void _toggleEpisodeWatched(int episodeId) {
    final repository = _repository;
    final state = _userState;
    if (repository == null || state == null) {
      return;
    }
    final watched = state.episode(episodeId)?.completed ?? false;
    unawaited(_mutate(() => repository.setEpisodeWatched(episodeId, !watched)));
  }

  void _setEpisodeRating(int episodeId, int? rating) {
    final repository = _repository;
    final state = _userState;
    if (repository == null || state == null) {
      return;
    }
    final current = state.episode(episodeId)?.rating;
    final next = rating != null && current == rating ? null : rating;
    unawaited(_mutate(() => repository.setEpisodeRating(episodeId, next)));
  }

  @override
  Widget build(BuildContext context) {
    final authenticated = _account?.isAuthenticated ?? false;
    final data = _DetailAccountData(
      slug: _slug,
      authenticated: authenticated,
      userState: authenticated ? _userState : null,
      busy: _busy,
      toggleFavorite: _toggleFavorite,
      toggleWatched: _toggleWatched,
      setRating: _setRating,
      toggleSeasonWatched: _toggleSeasonWatched,
      toggleEpisodeWatched: _toggleEpisodeWatched,
      setEpisodeRating: _setEpisodeRating,
    );
    return _DetailAccountScope(
      data: data,
      child: _DetailContent(state: widget.state),
    );
  }
}

class _DetailContent extends StatelessWidget {
  const _DetailContent({required this.state});

  final MediaDetailState state;

  @override
  Widget build(BuildContext context) {
    final detail = state.detail!;
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 900;
    final horizontal = wide ? 48.0 : 18.0;

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          stretch: true,
          expandedHeight: wide ? 340 : 210,
          backgroundColor: context.palette.background,
          surfaceTintColor: Colors.transparent,
          leadingWidth: 64,
          leading: Padding(
            padding: const EdgeInsets.only(left: 12, top: 6, bottom: 6),
            child: IconButton(
              onPressed: () => _goBack(context),
              tooltip: 'Volver',
              icon: const Icon(Icons.arrow_back),
              style: IconButton.styleFrom(
                backgroundColor: Colors.black.withValues(alpha: 0.45),
                foregroundColor: Colors.white,
              ),
            ),
          ),
          flexibleSpace: FlexibleSpaceBar(
            collapseMode: CollapseMode.parallax,
            background: _Backdrop(
              imageUrl: detail.backdropUrl ?? detail.posterUrl,
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Padding(
                padding: EdgeInsets.fromLTRB(horizontal, 22, horizontal, 44),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MediaDetailHeader(
                      detail: detail,
                      posterWidth: wide ? 210 : 118,
                      primaryAction: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _PrimaryAction(state: state),
                          const SizedBox(height: 12),
                          const _AccountMediaControls(),
                        ],
                      ),
                    ),
                    if (detail.seasons.isNotEmpty) ...[
                      const SizedBox(height: 34),
                      _EpisodesSection(state: state),
                    ] else if (!detail.hasMovieVideo) ...[
                      const SizedBox(height: 30),
                      const _NoVideoNotice(),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Botones de favorito, visto y valoración del título para la cuenta actual.
class _AccountMediaControls extends StatelessWidget {
  const _AccountMediaControls();

  @override
  Widget build(BuildContext context) {
    final data = _DetailAccountScope.maybeOf(context);
    if (data == null) {
      return const SizedBox.shrink();
    }
    final palette = context.palette;
    if (!data.authenticated) {
      return OutlinedButton.icon(
        onPressed: () => context.push(
          '/account/login?from=${Uri.encodeQueryComponent('/media/${data.slug}')}',
        ),
        icon: const Icon(Icons.person_outline, size: 18),
        label: const Text('Inicia sesión para guardar en tu cuenta'),
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.textSecondary,
          side: BorderSide(color: palette.border),
          textStyle: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }
    final state = data.userState;
    if (state == null) {
      return const SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }
    final favorite = state.favorite;
    final watched = state.watched;
    final rating = state.rating ?? 0;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        FilterChip(
          selected: favorite,
          onSelected: data.busy ? null : (_) => data.toggleFavorite(),
          avatar: Icon(
            favorite ? Icons.favorite : Icons.favorite_border,
            size: 17,
            color: favorite ? palette.accent : palette.textSecondary,
          ),
          label: Text(favorite ? 'En favoritos' : 'Favorito'),
        ),
        FilterChip(
          selected: watched,
          onSelected: data.busy ? null : (_) => data.toggleWatched(),
          avatar: Icon(
            watched ? Icons.check_circle : Icons.check_circle_outline,
            size: 17,
            color: watched ? palette.accent : palette.textSecondary,
          ),
          label: Text(watched ? 'Visto' : 'Marcar visto'),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Text(
                'Tu nota',
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            for (var value = 1; value <= 5; value++)
              IconButton(
                tooltip: '$value estrellas',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
                iconSize: 21,
                onPressed: data.busy ? null : () => data.setRating(value),
                icon: Icon(
                  value <= rating
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                  color: value <= rating
                      ? const Color(0xFFFFC107)
                      : palette.textSecondary,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Backdrop extends StatelessWidget {
  const _Backdrop({this.imageUrl});

  final Uri? imageUrl;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        PosterImage(url: imageUrl, borderRadius: BorderRadius.zero),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x99000000), Color(0x22000000), Color(0xFF141414)],
              stops: [0, 0.45, 1],
            ),
          ),
        ),
      ],
    );
  }
}

class _PrimaryAction extends StatelessWidget {
  const _PrimaryAction({required this.state});

  final MediaDetailState state;

  @override
  Widget build(BuildContext context) {
    final detail = state.detail!;
    final seasons = detail.seasons;

    if (seasons.isEmpty) {
      final playable = detail.hasMovieVideo;
      return FilledButton.icon(
        onPressed: playable
            ? () => context.push('/watch/${Uri.encodeComponent(detail.slug)}')
            : null,
        icon: const Icon(Icons.play_arrow_rounded),
        label: Text(playable ? 'Reproducir' : 'Sin vídeo disponible'),
      );
    }

    final season = state.season;
    Episode? playableEpisode;
    if (!state.seasonLoading && season != null) {
      final selected = state.selectedEpisodeNumber;
      if (selected != null) {
        for (final episode in season.episodes) {
          if (episode.episodeNumber == selected && episode.isPlayable) {
            playableEpisode = episode;
            break;
          }
        }
      }
      if (playableEpisode == null) {
        for (final episode in season.episodes) {
          if (episode.isPlayable) {
            playableEpisode = episode;
            break;
          }
        }
      }
    }

    if (state.seasonLoading) {
      return FilledButton.icon(
        onPressed: null,
        icon: const SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        label: const Text('Cargando episodios…'),
      );
    }

    final episode = playableEpisode;
    if (episode == null) {
      return FilledButton.icon(
        onPressed: null,
        icon: const Icon(Icons.play_arrow_rounded),
        label: const Text('Sin episodios disponibles'),
      );
    }

    final seasonNumber = season!.seasonNumber;
    return FilledButton.icon(
      onPressed: () => context.push(
        '/watch/${Uri.encodeComponent(detail.slug)}/$seasonNumber/${episode.episodeNumber}',
      ),
      icon: const Icon(Icons.play_arrow_rounded),
      label: Text('Reproducir T${seasonNumber}E${episode.episodeNumber}'),
    );
  }
}

class _EpisodesSection extends StatelessWidget {
  const _EpisodesSection({required this.state});

  final MediaDetailState state;

  @override
  Widget build(BuildContext context) {
    final detail = state.detail!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Episodios',
              style: TextStyle(
                color: context.palette.textPrimary,
                fontSize: 21,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            const Spacer(),
            if (detail.episodeCount > 0)
              Text(
                '${detail.episodeCount} en total',
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 13,
                ),
              ),
          ],
        ),
        if (detail.seasons.length > 1) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final season in detail.seasons)
                ChoiceChip(
                  label: Text(_seasonLabel(season)),
                  selected: state.selectedSeasonNumber == season.seasonNumber,
                  onSelected: (_) => context.read<MediaDetailBloc>().add(
                    MediaDetailSeasonSelected(season.seasonNumber),
                  ),
                ),
            ],
          ),
        ],
        _SeasonWatcher(state: state),
        const SizedBox(height: 14),
        _SeasonBody(state: state),
      ],
    );
  }

  String _seasonLabel(SeasonSummary season) {
    final title = season.title?.trim();
    if (title != null && title.isNotEmpty && season.seasonNumber != 0) {
      return 'T${season.seasonNumber} · $title';
    }
    return season.displayTitle;
  }
}

class _SeasonWatcher extends StatelessWidget {
  const _SeasonWatcher({required this.state});

  final MediaDetailState state;

  @override
  Widget build(BuildContext context) {
    final data = _DetailAccountScope.maybeOf(context);
    final detail = state.detail;
    if (data == null ||
        !data.authenticated ||
        detail == null ||
        detail.seasons.isEmpty) {
      return const SizedBox.shrink();
    }
    final seasonNumber =
        state.selectedSeasonNumber ?? detail.seasons.first.seasonNumber;
    final user = data.userState;
    final watched = user?.seasonWatched(seasonNumber) ?? false;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: user == null || data.busy
              ? null
              : () => data.toggleSeasonWatched(seasonNumber),
          icon: Icon(
            watched ? Icons.check_circle : Icons.check_circle_outline,
            size: 18,
          ),
          label: Text(
            watched
                ? 'Temporada $seasonNumber vista'
                : 'Marcar temporada $seasonNumber como vista',
          ),
        ),
      ),
    );
  }
}

class _EpisodeAccountFooter extends StatelessWidget {
  const _EpisodeAccountFooter({required this.episodeId});

  final int episodeId;

  @override
  Widget build(BuildContext context) {
    final data = _DetailAccountScope.maybeOf(context);
    if (data == null || !data.authenticated) {
      return const SizedBox.shrink();
    }
    final palette = context.palette;
    final user = data.userState;
    final state = user?.episode(episodeId);
    final watched = state?.completed ?? false;
    final rating = state?.rating ?? 0;
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        TextButton.icon(
          onPressed: user == null || data.busy
              ? null
              : () => data.toggleEpisodeWatched(episodeId),
          icon: Icon(
            watched ? Icons.check_circle : Icons.check_circle_outline,
            size: 16,
          ),
          label: Text(watched ? 'Visto' : 'Marcar visto'),
          style: TextButton.styleFrom(
            foregroundColor: watched ? palette.accent : palette.textSecondary,
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            textStyle: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        for (var value = 1; value <= 5; value++)
          IconButton(
            tooltip: 'Valorar episodio con $value',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            padding: EdgeInsets.zero,
            iconSize: 18,
            onPressed: user == null || data.busy
                ? null
                : () => data.setEpisodeRating(episodeId, value),
            icon: Icon(
              value <= rating ? Icons.star_rounded : Icons.star_border_rounded,
              color: value <= rating
                  ? const Color(0xFFFFC107)
                  : palette.textSecondary,
            ),
          ),
      ],
    );
  }
}

class _SeasonBody extends StatelessWidget {
  const _SeasonBody({required this.state});

  final MediaDetailState state;

  @override
  Widget build(BuildContext context) {
    if (state.seasonLoading) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: CircularProgressIndicator(color: context.palette.accent),
        ),
      );
    }

    if (state.seasonError != null) {
      return _InlineError(
        message: state.seasonError!,
        onRetry: () =>
            context.read<MediaDetailBloc>().add(const MediaDetailSeasonRetry()),
      );
    }

    final season = state.season;
    if (season == null || season.episodes.isEmpty) {
      return const AppEmptyView(
        message: 'Esta temporada todavía no tiene episodios publicados.',
        icon: Icons.video_library_outlined,
      );
    }

    final slug = state.detail!.slug;
    final account = _DetailAccountScope.maybeOf(context);
    final user = account?.authenticated == true ? account?.userState : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final twoColumns = constraints.maxWidth >= 840;
        final tileWidth = twoColumns
            ? (constraints.maxWidth - 14) / 2
            : constraints.maxWidth;

        return Wrap(
          spacing: 14,
          runSpacing: 12,
          children: [
            for (final episode in season.episodes)
              SizedBox(
                width: tileWidth,
                child: EpisodeTile(
                  episode: episode,
                  watched: user?.episode(episode.id)?.completed ?? false,
                  highlighted:
                      state.selectedEpisodeNumber == episode.episodeNumber,
                  onPlay: episode.isPlayable
                      ? () => context.push(
                          '/watch/${Uri.encodeComponent(slug)}/${season.seasonNumber}/${episode.episodeNumber}',
                        )
                      : null,
                  footer: account?.authenticated == true
                      ? _EpisodeAccountFooter(episodeId: episode.id)
                      : null,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF2C2C3A)),
      ),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.palette.textSecondary),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Reintentar'),
          ),
        ],
      ),
    );
  }
}

class _NoVideoNotice extends StatelessWidget {
  const _NoVideoNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF2C2C3A)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, color: context.palette.textSecondary),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Todavía no hay vídeos asociados a este título. '
              'Añade archivos a la biblioteca del servidor para poder reproducirlo.',
              style: TextStyle(
                color: context.palette.textSecondary,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

void _goBack(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go('/');
  }
}
