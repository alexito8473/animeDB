import 'package:anime_multi_platform/shared/player/data/player_preferences.dart';
import 'package:anime_multi_platform/shared/player/presentation/player_screen.dart'
    as shared;
import 'package:anime_multi_platform/shared/widgets/app_state_views.dart';
import 'package:anime_multi_platform/ui/domain/entities/player/playback_request.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../bloc/player/player_bloc.dart';
import '../../bloc/player/player_event.dart';
import '../../bloc/player/player_state.dart';

/// Envuelve el reproductor compartido con la carga del BLoC.
class PlayerScreen extends StatelessWidget {
  const PlayerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: BlocBuilder<PlayerBloc, PlayerState>(
        buildWhen: (previous, current) =>
            previous.status != current.status ||
            previous.error != current.error ||
            previous.request?.resumeKey != current.request?.resumeKey,
        builder: (context, state) {
          switch (state.status) {
            case PlayerStatus.initial:
            case PlayerStatus.loading:
              return const _PlayerShell(
                child: AppLoadingView(message: 'Preparando la reproducción…'),
              );
            case PlayerStatus.failure:
              return _PlayerShell(
                child: AppErrorView(
                  message:
                      state.error ?? 'No se pudo preparar la reproducción.',
                  onRetry: () =>
                      context.read<PlayerBloc>().add(const PlayerRetry()),
                ),
              );
            case PlayerStatus.ready:
              final request = state.request;
              if (request == null) {
                return const _PlayerShell(
                  child: AppErrorView(
                    message: 'No se encontró la solicitud de reproducción.',
                  ),
                );
              }
              return _ReadyPlayer(
                key: ValueKey(request.resumeKey),
                request: request,
                startAtSeconds: state.startAtSeconds,
              );
          }
        },
      ),
    );
  }
}

class _ReadyPlayer extends StatelessWidget {
  const _ReadyPlayer({super.key, required this.request, this.startAtSeconds});

  final PlaybackRequest request;
  final int? startAtSeconds;

  @override
  Widget build(BuildContext context) {
    final preferences = context.read<PlayerPreferences>();
    final startAt = startAtSeconds;
    return shared.PlayerScreen(
      request: request,
      settings: preferences.snapshot,
      initialPosition: startAt != null && startAt > 0
          ? Duration(seconds: startAt)
          : null,
    );
  }
}

class _PlayerShell extends StatelessWidget {
  const _PlayerShell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: IconButton(
                onPressed: () => _goBack(context),
                tooltip: 'Volver',
                icon: const Icon(Icons.arrow_back, color: Colors.white),
              ),
            ),
          ),
          Expanded(child: child),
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
