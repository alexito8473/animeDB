import 'dart:async';

import 'package:anime_multi_platform/app/account/account_controller.dart';
import 'package:anime_multi_platform/ui/data/models/account/account_models.dart';
import 'package:anime_multi_platform/ui/data/repositories/account/account_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'continue_watching_row.dart';

/// Fila «Seguir viendo» del inicio.
///
/// Solo se muestra con sesión iniciada. Se recarga cuando la cuenta inicia o
/// cierra sesión y cuando cambia la biblioteca (favoritos, progreso, etc.).
class HomeContinueWatchingSection extends StatefulWidget {
  const HomeContinueWatchingSection({super.key});

  @override
  State<HomeContinueWatchingSection> createState() =>
      _HomeContinueWatchingSectionState();
}

class _HomeContinueWatchingSectionState
    extends State<HomeContinueWatchingSection> {
  AccountController? _account;
  AccountRepository? _repository;
  int _seenRevision = -1;
  bool _wasAuthenticated = false;
  int _requestToken = 0;
  List<WatchProgress> _items = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final account = context.read<AccountController>();
    if (!identical(account, _account)) {
      _account?.removeListener(_onAccountChanged);
      _account = account..addListener(_onAccountChanged);
      _repository = context.read<AccountRepository>();
      _wasAuthenticated = account.isAuthenticated;
      _seenRevision = account.libraryRevision;
      if (_wasAuthenticated) {
        unawaited(_load());
      }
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
    if (!account.isAuthenticated) {
      _wasAuthenticated = false;
      _seenRevision = account.libraryRevision;
      _requestToken++;
      if (_items.isNotEmpty) {
        setState(() => _items = const []);
      }
      return;
    }
    if (!_wasAuthenticated || account.libraryRevision != _seenRevision) {
      _wasAuthenticated = true;
      _seenRevision = account.libraryRevision;
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    final repository = _repository;
    final account = _account;
    if (repository == null || account == null || !account.isAuthenticated) {
      return;
    }
    final token = ++_requestToken;
    try {
      final items = await repository.continueWatching(limit: 12);
      if (!mounted ||
          token != _requestToken ||
          _account?.isAuthenticated != true) {
        return;
      }
      setState(() => _items = items);
    } catch (_) {
      // Si falla la carga, el resto del inicio sigue disponible sin la fila.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_account?.isAuthenticated != true || _items.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 32),
      child: ContinueWatchingRow(items: _items),
    );
  }
}
