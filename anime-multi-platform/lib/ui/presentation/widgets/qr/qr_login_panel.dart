import 'dart:async';

import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/core/utils/error_messages.dart';
import 'package:anime_multi_platform/ui/data/models/qr/qr_login_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../auth/auth_form_scaffold.dart';

/// Muestra el QR de inicio de sesión y consulta periódicamente su estado hasta
/// que otro dispositivo lo autoriza, caduca o se genera uno nuevo.
class QrLoginPanel<T> extends StatefulWidget {
  const QrLoginPanel({
    super.key,
    required this.kind,
    required this.rememberMe,
    required this.start,
    required this.poll,
    required this.onConfirmed,
    required this.onUsePassword,
  });

  final QrLoginKind kind;

  /// Si cambia, se genera un ticket nuevo para que el backend aplique la
  /// preferencia de duración de sesión.
  final bool rememberMe;
  final Future<QrLoginTicket> Function() start;
  final Future<QrLoginPollResponse<T>> Function(QrLoginTicket ticket) poll;
  final ValueChanged<T> onConfirmed;
  final VoidCallback onUsePassword;

  @override
  State<QrLoginPanel<T>> createState() => _QrLoginPanelState<T>();
}

class _QrLoginPanelState<T> extends State<QrLoginPanel<T>> {
  QrLoginTicket? _ticket;
  DateTime? _expiresAt;
  bool _loading = true;
  bool _polling = false;
  bool _expired = false;
  String? _error;
  int _secondsLeft = 0;
  int _totalSeconds = 0;
  int _epoch = 0;
  Timer? _countdown;
  Timer? _poller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _begin();
      }
    });
  }

  @override
  void didUpdateWidget(covariant QrLoginPanel<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rememberMe != widget.rememberMe ||
        oldWidget.kind != widget.kind) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _begin();
        }
      });
    }
  }

  @override
  void dispose() {
    _epoch += 1;
    _stopTimers();
    super.dispose();
  }

  Future<void> _begin() async {
    final epoch = ++_epoch;
    _stopTimers();
    setState(() {
      _loading = true;
      _expired = false;
      _error = null;
      _ticket = null;
      _expiresAt = null;
      _secondsLeft = 0;
      _totalSeconds = 0;
      _polling = false;
    });

    try {
      final ticket = await widget.start();
      if (!mounted || epoch != _epoch) {
        return;
      }
      final expiresAt = ticket.expiresAt;
      final rawRemaining = expiresAt?.difference(DateTime.now()).inSeconds ?? 0;
      final total = rawRemaining < 0 ? 0 : rawRemaining;
      final expired = expiresAt != null && total <= 0;
      setState(() {
        _ticket = ticket;
        _expiresAt = expiresAt;
        _totalSeconds = total;
        _secondsLeft = total;
        _expired = expired;
        _loading = false;
      });
      if (!expired) {
        _startTimers(ticket, epoch);
      }
    } catch (error) {
      if (!mounted || epoch != _epoch) {
        return;
      }
      setState(() {
        _loading = false;
        _error = messageFromError(error);
      });
    }
  }

  void _startTimers(QrLoginTicket ticket, int epoch) {
    final expiresAt = ticket.expiresAt;
    if (expiresAt != null) {
      _countdown = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || epoch != _epoch) {
          return;
        }
        final remaining = _remainingSeconds();
        if (remaining <= 0) {
          _markExpired();
        } else if (remaining != _secondsLeft) {
          setState(() => _secondsLeft = remaining);
        }
      });
    }
    _poller = Timer.periodic(ticket.pollInterval, (_) {
      if (!mounted || epoch != _epoch) {
        return;
      }
      _poll(ticket, epoch);
    });
  }

  Future<void> _poll(QrLoginTicket ticket, int epoch) async {
    if (_polling || _expired || _error != null) {
      return;
    }
    _polling = true;
    try {
      final result = await widget.poll(ticket);
      if (!mounted || epoch != _epoch) {
        return;
      }
      if (result.status == QrLoginStatus.pending) {
        return;
      }
      if (result.status == QrLoginStatus.expired) {
        _markExpired();
        return;
      }
      final session = result.session;
      if (session == null) {
        _stopTimers();
        setState(() {
          _error =
              'El servidor confirmó el acceso pero no devolvió la sesión. Genera un código nuevo.';
        });
        return;
      }
      _stopTimers();
      _epoch += 1;
      _polling = false;
      widget.onConfirmed(session);
    } catch (error) {
      if (!mounted || epoch != _epoch) {
        return;
      }
      _stopTimers();
      setState(() {
        _error = messageFromError(error);
      });
    } finally {
      _polling = false;
    }
  }

  int _remainingSeconds() {
    final expiresAt = _expiresAt;
    if (expiresAt == null) {
      return _secondsLeft;
    }
    final diff = expiresAt.difference(DateTime.now()).inSeconds;
    return diff < 0 ? 0 : diff;
  }

  void _markExpired() {
    _stopTimers();
    if (!mounted) {
      return;
    }
    setState(() {
      _expired = true;
      _loading = false;
      _secondsLeft = 0;
    });
  }

  void _stopTimers() {
    _countdown?.cancel();
    _countdown = null;
    _poller?.cancel();
    _poller = null;
  }

  String _formatSeconds(int seconds) {
    final minutes = seconds ~/ 60;
    final rest = (seconds % 60).toString().padLeft(2, '0');
    return '$minutes:$rest';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isAccount = widget.kind == QrLoginKind.account;
    final instruction = isAccount
        ? 'Abre AnimeDB en tu otro dispositivo (app o web) con tu cuenta iniciada, entra en la pestaña Cuenta y pulsa «Escanear QR».'
        : 'Abre AnimeDB en tu otro dispositivo (app o web) con una sesión de administrador, entra en la pestaña Administración y pulsa «Escanear QR».';

    return Column(
      key: const ValueKey('qr-login-panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Escanea este código QR',
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          instruction,
          style: TextStyle(
            color: palette.textSecondary,
            fontSize: 13,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 18),
        if (_loading)
          const SizedBox(
            height: 236,
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null) ...[
          AuthBanner(message: _error!),
          FilledButton.icon(
            onPressed: _begin,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Generar un código nuevo'),
          ),
        ] else if (_expired) ...[
          SizedBox(
            height: 120,
            child: Center(
              child: Icon(
                Icons.timer_off_outlined,
                size: 56,
                color: palette.textSecondary,
              ),
            ),
          ),
          Text(
            'El código QR ha caducado.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _begin,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Generar un código nuevo'),
          ),
        ] else if (_ticket != null) ...[
          Center(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: QrImageView(
                key: const ValueKey('qr-login-image'),
                data: _ticket!.qrData,
                version: QrVersions.auto,
                size: 224,
                backgroundColor: Colors.white,
                errorCorrectionLevel: QrErrorCorrectLevel.M,
                semanticsLabel: 'Código QR para iniciar sesión en AnimeDB',
              ),
            ),
          ),
          if (_expiresAt != null) ...[
            const SizedBox(height: 14),
            Text(
              _secondsLeft > 0
                  ? 'Caduca en ${_formatSeconds(_secondsLeft)}'
                  : 'Caducando...',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                minHeight: 5,
                value: _totalSeconds <= 0
                    ? 0
                    : (_secondsLeft / _totalSeconds).clamp(0.0, 1.0),
                backgroundColor: palette.surfaceElevated,
                color: palette.accent,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.center,
            child: TextButton.icon(
              onPressed: _begin,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Generar otro código'),
            ),
          ),
        ],
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: widget.onUsePassword,
          icon: const Icon(Icons.password_rounded, size: 18),
          label: Text(
            isAccount ? 'Usar correo y contraseña' : 'Usar usuario y contraseña',
          ),
        ),
      ],
    );
  }
}
