import 'package:anime_multi_platform/app/account/account_controller.dart';
import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/core/config/app_config.dart';
import 'package:anime_multi_platform/shared/widgets/app_focus_ring.dart';
import 'package:anime_multi_platform/shared/widgets/app_state_views.dart';
import 'package:anime_multi_platform/shared/widgets/poster_image.dart';
import 'package:anime_multi_platform/ui/data/models/account/account_models.dart';
import 'package:anime_multi_platform/ui/data/models/catalog/catalog_models.dart';
import 'package:anime_multi_platform/ui/data/repositories/account/account_repository.dart';
import 'package:anime_multi_platform/ui/presentation/widgets/media/media_row.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class AccountDashboardScreen extends StatefulWidget {
  const AccountDashboardScreen({super.key, this.embedded = false});

  /// Se muestra dentro de la pestaña Cuenta del Home sin `Scaffold` propio.
  final bool embedded;

  @override
  State<AccountDashboardScreen> createState() => _AccountDashboardScreenState();
}

class _AccountDashboardScreenState extends State<AccountDashboardScreen> {
  AccountController? _account;
  int _seenRevision = -1;
  bool _loading = true;
  String? _error;

  AccountSummary? _summary;
  List<WatchProgress> _continueWatching = const [];
  List<WatchProgress> _history = const [];
  List<RatedMedia> _ratings = const [];
  List<Recommendation> _recommendations = const [];
  List<MediaSummaryModel> _favorites = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final account = context.read<AccountController>();
    if (!identical(account, _account)) {
      _account?.removeListener(_onAccountChanged);
      _account = account..addListener(_onAccountChanged);
      _seenRevision = account.libraryRevision;
      _load();
    }
  }

  @override
  void dispose() {
    _account?.removeListener(_onAccountChanged);
    super.dispose();
  }

  void _onAccountChanged() {
    final account = _account;
    if (account == null || !mounted) {
      return;
    }
    if (account.libraryRevision != _seenRevision && account.isAuthenticated) {
      _seenRevision = account.libraryRevision;
      _load();
    }
  }

  Future<void> _load() async {
    final repository = context.read<AccountRepository>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<Object>([
        repository.summary(),
        repository.continueWatching(),
        repository.history(limit: 30),
        repository.ratings(),
        repository.recommendations(),
        repository.favorites(),
      ]);
      if (!mounted) {
        return;
      }
      setState(() {
        _summary = results[0] as AccountSummary;
        _continueWatching = results[1] as List<WatchProgress>;
        _history = results[2] as List<WatchProgress>;
        _ratings = results[3] as List<RatedMedia>;
        _recommendations = results[4] as List<Recommendation>;
        _favorites = results[5] as List<MediaSummaryModel>;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  Future<void> _logout() async {
    await context.read<AccountController>().logout();
    if (mounted && !widget.embedded) {
      _back();
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = context.watch<AccountController>();
    final session = account.session;
    final palette = context.palette;
    final width = MediaQuery.sizeOf(context).width;
    final horizontal = width >= 900 ? 40.0 : 18.0;

    final content = SafeArea(
      bottom: !widget.embedded,
      child: RefreshIndicator(
        color: palette.accent,
        onRefresh: _load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(horizontal, 18, horizontal, 8),
                child: _Header(
                  session: session,
                  onBack: widget.embedded ? null : _back,
                  onScanQr: () => context.push('/account/qr-scan'),
                  onChangePassword: () =>
                      context.push('/account/change-password'),
                  onLogout: account.busy ? null : _logout,
                ),
              ),
            ),
            if (_loading)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: AppLoadingView(),
              )
            else if (_error != null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: AppErrorView(
                  message: 'No se pudo cargar tu cuenta.\n$_error',
                  onRetry: _load,
                ),
              )
            else ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(horizontal, 6, horizontal, 14),
                  child: _SummaryStrip(summary: _summary),
                ),
              ),
              if (_continueWatching.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(horizontal, 12, horizontal, 8),
                    child: _ContinueWatching(
                      items: _continueWatching,
                      onOpen: _openProgress,
                    ),
                  ),
                ),
              if (_favorites.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 8),
                    child: MediaRow(
                      title: 'Favoritos',
                      items: _favorites
                          .map(
                            (model) => model.toEntity(
                              context.read<AppConfig>().resolveUrl,
                            ),
                          )
                          .toList(growable: false),
                    ),
                  ),
                ),
              if (_recommendations.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 8),
                    child: MediaRow(
                      title: 'Recomendados para ti',
                      items: _recommendations
                          .map(
                            (item) => item.media.toEntity(
                              context.read<AppConfig>().resolveUrl,
                            ),
                          )
                          .toList(growable: false),
                    ),
                  ),
                ),
              if (_ratings.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(horizontal, 14, horizontal, 8),
                    child: _RatingsSection(ratings: _ratings),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(horizontal, 14, horizontal, 8),
                  child: _HistorySection(
                    items: _history,
                    onOpen: _openProgress,
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 40)),
            ],
          ],
        ),
      ),
    );

    if (widget.embedded) {
      return content;
    }
    return Scaffold(backgroundColor: palette.background, body: content);
  }

  void _openProgress(WatchProgress item) {
    final separator = item.resumePath.contains('?') ? '&' : '?';
    final target = item.positionSeconds > 5
        ? '${item.resumePath}${separator}t=${item.positionSeconds}'
        : item.resumePath;
    context.push(target);
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.session,
    required this.onBack,
    required this.onScanQr,
    required this.onChangePassword,
    required this.onLogout,
  });

  final AccountSession? session;
  final VoidCallback? onBack;
  final VoidCallback onScanQr;
  final VoidCallback onChangePassword;
  final VoidCallback? onLogout;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final name = session?.displayName ?? 'Mi cuenta';
    final initial = name.trim().isEmpty ? 'U' : name.trim()[0].toUpperCase();

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 12,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: palette.accentSoft,
              child: Text(
                initial,
                style: TextStyle(
                  color: palette.accent,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (session != null)
                  Text(
                    session!.email,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 13,
                    ),
                  ),
              ],
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (onBack != null)
              OutlinedButton.icon(
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back, size: 18),
                label: const Text('Volver'),
              ),
            FilledButton.icon(
              onPressed: onScanQr,
              icon: const Icon(Icons.qr_code_scanner, size: 18),
              label: const Text('Escanear QR'),
            ),
            OutlinedButton.icon(
              onPressed: onChangePassword,
              icon: const Icon(Icons.password_outlined, size: 18),
              label: const Text('Cambiar contraseña'),
            ),
            OutlinedButton.icon(
              onPressed: onLogout,
              icon: const Icon(Icons.logout, size: 18),
              label: const Text('Cerrar sesión'),
            ),
          ],
        ),
      ],
    );
  }
}

class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip({required this.summary});

  final AccountSummary? summary;

  @override
  Widget build(BuildContext context) {
    final data = summary;
    if (data == null) {
      return const SizedBox.shrink();
    }
    final items = [
      (icon: Icons.favorite_border, label: 'Favoritos', value: data.favorites),
      (
        icon: Icons.star_border,
        label: 'Valoraciones',
        value: data.mediaRatings,
      ),
      (
        icon: Icons.check_circle_outline,
        label: 'Episodios vistos',
        value: data.episodesCompleted,
      ),
      (
        icon: Icons.play_circle_outline,
        label: 'En curso',
        value: data.inProgress,
      ),
    ];
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final item in items)
          Container(
            width: 170,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: context.palette.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.palette.border),
            ),
            child: Row(
              children: [
                Icon(item.icon, color: context.palette.accent, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${item.value}',
                        style: TextStyle(
                          color: context.palette.textPrimary,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.palette.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ContinueWatching extends StatelessWidget {
  const _ContinueWatching({required this.items, required this.onOpen});

  final List<WatchProgress> items;
  final ValueChanged<WatchProgress> onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final cardWidth = wide ? 210.0 : 172.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Continuar viendo',
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 178,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final item = items[index];
              return SizedBox(
                width: cardWidth,
                child: _ProgressCard(item: item, onTap: () => onOpen(item)),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.item, required this.onTap});

  final WatchProgress item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fraction = (item.percent / 100).clamp(0.0, 1.0);
    return AppFocusRing(
      borderRadius: BorderRadius.circular(12),
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          focusColor: palette.focusSoft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PosterImage(
                      url: item.posterUrl,
                      borderRadius: BorderRadius.zero,
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: LinearProgressIndicator(
                        value: fraction,
                        minHeight: 4,
                        backgroundColor: Colors.black54,
                        color: palette.accent,
                      ),
                    ),
                    if (item.completed)
                      const Positioned(
                        top: 6,
                        right: 6,
                        child: Icon(
                          Icons.check_circle,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.mediaTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RatingsSection extends StatelessWidget {
  const _RatingsSection({required this.ratings});

  final List<RatedMedia> ratings;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Tus valoraciones',
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final rated in ratings)
              AppFocusRing(
                borderRadius: BorderRadius.circular(12),
                child: Material(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(12),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => context.push(
                      '/media/${Uri.encodeComponent(rated.media.slug)}',
                    ),
                    focusColor: palette.focusSoft,
                    child: SizedBox(
                      width: 250,
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 52,
                              height: 78,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: PosterImage(
                                  url: context.read<AppConfig>().resolveUrl(
                                    rated.media.posterUrl,
                                  ),
                                  borderRadius: BorderRadius.zero,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    rated.media.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: palette.textPrimary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      for (var i = 1; i <= 5; i++)
                                        Icon(
                                          i <= rated.rating
                                              ? Icons.star_rounded
                                              : Icons.star_outline_rounded,
                                          size: 15,
                                          color: palette.accent,
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _HistorySection extends StatelessWidget {
  const _HistorySection({required this.items, required this.onOpen});

  final List<WatchProgress> items;
  final ValueChanged<WatchProgress> onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Historial',
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        if (items.isEmpty)
          Text(
            'Todavía no has empezado a ver nada. Tu progreso aparecerá aquí.',
            style: TextStyle(color: palette.textSecondary, fontSize: 13.5),
          )
        else
          Column(
            children: [
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppFocusRing(
                    borderRadius: BorderRadius.circular(12),
                    child: Material(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(12),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => onOpen(item),
                        focusColor: palette.focusSoft,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 42,
                                height: 63,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: PosterImage(
                                    url: item.posterUrl,
                                    borderRadius: BorderRadius.zero,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      item.mediaTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: palette.textPrimary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      item.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: palette.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    LinearProgressIndicator(
                                      value: (item.percent / 100).clamp(
                                        0.0,
                                        1.0,
                                      ),
                                      minHeight: 4,
                                      backgroundColor: palette.surfaceElevated,
                                      color: palette.accent,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                item.completed ? 'Visto' : '${item.percent}%',
                                style: TextStyle(
                                  color: palette.textSecondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
