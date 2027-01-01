import 'dart:async';

import 'package:anime_multi_platform/app/theme/app_theme.dart';
import 'package:anime_multi_platform/core/utils/error_messages.dart';
import 'package:anime_multi_platform/ui/data/models/qr/qr_login_models.dart';
import 'package:anime_multi_platform/ui/data/repositories/account/account_repository.dart';
import 'package:anime_multi_platform/ui/data/repositories/admin/admin_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../auth/auth_form_scaffold.dart';

/// Permite sustituir la vista de cámara en pruebas de widgets.
typedef QrScannerPreviewBuilder =
    Widget Function(BuildContext context, ValueChanged<String> onDetected);

/// Pantalla de escaneo para autorizar el inicio de sesión en otro dispositivo.
class QrLoginScannerScreen extends StatefulWidget {
  const QrLoginScannerScreen({
    super.key,
    required this.kind,
    required this.approve,
    required this.returnLocation,
    this.scannerBuilder,
  });

  final QrLoginKind kind;
  final Future<void> Function(String qrData) approve;
  final String returnLocation;
  final QrScannerPreviewBuilder? scannerBuilder;

  @override
  State<QrLoginScannerScreen> createState() => _QrLoginScannerScreenState();
}

class _QrLoginScannerScreenState extends State<QrLoginScannerScreen> {
  MobileScannerController? _controller;
  bool _busy = false;
  bool _approved = false;
  String? _error;
  String? _notice;
  String? _pendingPayload;

  bool get _scannerSupported {
    if (kIsWeb) {
      return true;
    }
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  @override
  void initState() {
    super.initState();
    if (widget.scannerBuilder == null && _scannerSupported) {
      _controller = MobileScannerController(
        formats: const [BarcodeFormat.qrCode],
        detectionSpeed: DetectionSpeed.noDuplicates,
      );
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(widget.returnLocation);
    }
  }

  void _onDetected(String input) {
    if (!mounted || _busy || _approved || _pendingPayload != null) {
      return;
    }
    final validation = QrLoginPayload.validate(
      input,
      expectedKind: widget.kind,
    );
    if (!validation.isValid) {
      if (_notice != validation.error) {
        setState(() {
          _notice = validation.error;
          _error = null;
        });
      }
      return;
    }
    setState(() {
      _notice = null;
      _error = null;
      _pendingPayload = validation.raw;
    });
    _confirmAndApprove(validation.raw);
  }

  Future<void> _confirmAndApprove(String raw) async {
    final isAccount = widget.kind == QrLoginKind.account;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final palette = dialogContext.palette;
        return AlertDialog(
          backgroundColor: palette.surface,
          title: const Text('¿Autorizar inicio de sesión?'),
          content: Text(
            isAccount
                ? 'Se iniciará sesión en tu cuenta de AnimeDB en el dispositivo que muestra este código QR.'
                : 'Se iniciará una sesión de administración de AnimeDB en el dispositivo que muestra este código QR.',
            style: TextStyle(color: palette.textSecondary, height: 1.45),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Autorizar'),
            ),
          ],
        );
      },
    );
    if (!mounted) {
      return;
    }
    if (confirmed != true) {
      setState(() => _pendingPayload = null);
      return;
    }
    await _approve(raw);
  }

  Future<void> _approve(String raw) async {
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await widget.approve(raw);
      try {
        await _controller?.stop();
      } catch (_) {
        // Si la cámara ya estaba detenida no importa: el acceso ya se autorizó.
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _approved = true;
        _busy = false;
        _pendingPayload = null;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _pendingPayload = null;
        _error = messageFromError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isAccount = widget.kind == QrLoginKind.account;
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.surface,
        foregroundColor: palette.textPrimary,
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Cerrar',
          onPressed: _leave,
        ),
        title: Text(
          isAccount ? 'Escanear QR de tu cuenta' : 'Escanear QR de administración',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      body: _approved ? _buildSuccess(context) : _buildScanner(context),
    );
  }

  Widget _buildSuccess(BuildContext context) {
    final palette = context.palette;
    final isAccount = widget.kind == QrLoginKind.account;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.check_circle_outline,
              color: Color(0xFF46D369),
              size: 64,
            ),
            const SizedBox(height: 16),
            Text(
              isAccount
                  ? 'Inicio de sesión autorizado'
                  : 'Acceso de administración autorizado',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isAccount
                  ? 'Tu cuenta ya está iniciada en el dispositivo que mostraba el código QR.'
                  : 'El panel de administración ya está iniciado en el dispositivo que mostraba el código QR.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 14,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _leave,
              child: const Text('Volver'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScanner(BuildContext context) {
    final palette = context.palette;
    final isAccount = widget.kind == QrLoginKind.account;
    final preview =
        widget.scannerBuilder?.call(context, _onDetected) ??
        _buildCamera(context);

    return Column(
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              preview,
              IgnorePointer(
                child: Center(
                  child: Container(
                    width: 240,
                    height: 240,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.9),
                        width: 3,
                      ),
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
              ),
              if (_busy)
                const ColoredBox(
                  color: Colors.black54,
                  child: Center(child: CircularProgressIndicator()),
                ),
            ],
          ),
        ),
        Container(
          width: double.infinity,
          color: palette.surface,
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
          child: SafeArea(
            top: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isAccount
                      ? 'Apunta la cámara al QR que muestra la pantalla donde quieres iniciar tu cuenta.'
                      : 'Apunta la cámara al QR que muestra la pantalla de acceso de administración.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 13.5,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Solo autoriza códigos de pantallas de confianza.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  AuthBanner(message: _error!),
                ] else if (_notice != null) ...[
                  const SizedBox(height: 12),
                  AuthBanner(message: _notice!),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCamera(BuildContext context) {
    if (!_scannerSupported) {
      return _buildUnsupported(context);
    }
    final controller = _controller;
    if (controller == null) {
      return const ColoredBox(color: Colors.black);
    }
    return MobileScanner(
      controller: controller,
      onDetect: (capture) {
        for (final barcode in capture.barcodes) {
          final raw = barcode.rawValue;
          if (raw != null && raw.trim().isNotEmpty) {
            _onDetected(raw);
            break;
          }
        }
      },
      errorBuilder: (context, error) {
        final palette = context.palette;
        final message = switch (error.errorCode) {
          MobileScannerErrorCode.permissionDenied =>
            'Permiso de cámara denegado. Actívalo en los ajustes del dispositivo para escanear el QR.',
          MobileScannerErrorCode.unsupported =>
            'Este dispositivo no tiene una cámara disponible para escanear el QR.',
          _ => 'No se pudo iniciar la cámara. Inténtalo de nuevo.',
        };
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.no_photography_outlined,
                  color: palette.textSecondary,
                  size: 48,
                ),
                const SizedBox(height: 12),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: controller.start,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildUnsupported(BuildContext context) {
    final palette = context.palette;
    return ColoredBox(
      color: palette.surfaceElevated,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.no_photography_outlined,
                color: palette.textSecondary,
                size: 52,
              ),
              const SizedBox(height: 14),
              Text(
                'El escaneo con cámara no está disponible en este dispositivo.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Usa AnimeDB en otro dispositivo con cámara para escanear el código QR.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Punto de entrada para autorizar un inicio de sesión de cuenta.
class AccountQrScannerScreen extends StatelessWidget {
  const AccountQrScannerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repository = context.read<AccountRepository>();
    return QrLoginScannerScreen(
      kind: QrLoginKind.account,
      approve: repository.approveQrLogin,
      returnLocation: '/account',
    );
  }
}

/// Punto de entrada para autorizar un inicio de sesión de administración.
class AdminQrScannerScreen extends StatelessWidget {
  const AdminQrScannerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repository = context.read<AdminRepository>();
    return QrLoginScannerScreen(
      kind: QrLoginKind.admin,
      approve: repository.approveQrLogin,
      returnLocation: '/admin',
    );
  }
}
