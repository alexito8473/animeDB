import 'package:anime_multi_platform/ui/presentation/page/home/home_page.dart';
import 'package:anime_multi_platform/ui/presentation/page/media/media_detail_page.dart';
import 'package:anime_multi_platform/ui/presentation/page/player/player_page.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../ui/presentation/screen/account/account_change_password_screen.dart';
import '../../ui/presentation/screen/account/account_register_screen.dart';
import '../../ui/presentation/screen/admin/admin_change_password_screen.dart';
import '../../ui/presentation/screen/admin/admin_forgot_password_screen.dart';
import '../../ui/presentation/screen/admin/admin_register_screen.dart';
import '../../ui/presentation/screen/admin/admin_reset_password_screen.dart';
import '../../ui/presentation/widgets/qr/qr_login_scanner_screen.dart';
import '../account/account_controller.dart';
import '../admin/admin_controller.dart';
import '../theme/app_theme.dart';

GoRouter createRouter({
  required AccountController accountController,
  required AdminController adminController,
}) {
  return GoRouter(
    initialLocation: '/',
    refreshListenable: Listenable.merge([accountController, adminController]),
    redirect: (context, state) {
      final location = state.matchedLocation;
      final accountSignedIn = accountController.isAuthenticated;
      final adminSignedIn = adminController.isAuthenticated;
      final isAdminRoute =
          location == '/admin' || location.startsWith('/admin/');

      // Si la cuenta tiene un cambio de contraseña obligatorio, ninguna otra
      // ruta de usuario es accesible salvo la pantalla de cambio. La zona de
      // administración mantiene su propia sesión independiente.
      if (accountSignedIn &&
          accountController.mustChangePassword &&
          location != '/account/change-password' &&
          !isAdminRoute) {
        return '/account/change-password';
      }

      // ---------------- Cuenta pública ----------------
      // `/account` es el mismo Home con la pestaña Cuenta seleccionada.
      if (location == '/account' || location == '/account/login') {
        return location == '/account' ? null : '/account';
      }
      if (location == '/account/register') {
        return accountSignedIn ? '/account' : null;
      }
      if (location == '/account/change-password') {
        if (!accountSignedIn && !accountController.restoring) {
          return '/account';
        }
        return null;
      }
      if (location == '/account/qr-scan') {
        if (!accountSignedIn && !accountController.restoring) {
          return '/account';
        }
        return null;
      }

      // ---------------- Administración ----------------
      // `/admin` es el mismo Home con la pestaña Administración seleccionada.
      if (location == '/admin' || location.startsWith('/admin/')) {
        if (location == '/admin' || location == '/admin/login') {
          if (adminSignedIn && adminController.mustChangePassword) {
            return '/admin/change-password';
          }
          return location == '/admin' ? null : '/admin';
        }

        if (location == '/admin/register') {
          if (adminSignedIn) {
            return adminController.mustChangePassword
                ? '/admin/change-password'
                : '/admin';
          }
          return null;
        }

        if (location == '/admin/forgot-password' ||
            location == '/admin/reset-password') {
          return null;
        }

        if (!adminSignedIn && !adminController.restoring) {
          return '/admin';
        }
        if (adminController.mustChangePassword &&
            location != '/admin/change-password') {
          return '/admin/change-password';
        }
        return null;
      }

      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (context, state) => const HomePage()),
      GoRoute(
        path: '/media/:slug',
        builder: (context, state) {
          final query = state.uri.queryParameters;
          return MediaDetailPage(
            slug: state.pathParameters['slug'] ?? '',
            initialSeasonNumber: int.tryParse(query['season'] ?? ''),
            initialEpisodeNumber: int.tryParse(query['episode'] ?? ''),
          );
        },
      ),
      GoRoute(
        path: '/watch/:slug',
        builder: (context, state) {
          return PlayerPage(
            slug: state.pathParameters['slug'] ?? '',
            startAtSeconds: int.tryParse(state.uri.queryParameters['t'] ?? ''),
          );
        },
      ),
      GoRoute(
        path: '/watch/:slug/:season/:episode',
        builder: (context, state) {
          final season = int.tryParse(state.pathParameters['season'] ?? '');
          final episode = int.tryParse(state.pathParameters['episode'] ?? '');
          return PlayerPage(
            slug: state.pathParameters['slug'] ?? '',
            seasonNumber: season,
            episodeNumber: episode,
            startAtSeconds: int.tryParse(state.uri.queryParameters['t'] ?? ''),
          );
        },
      ),
      GoRoute(
        path: '/account',
        builder: (context, state) => const HomePage(initialTab: 2),
      ),
      GoRoute(path: '/account/login', redirect: (context, state) => '/account'),
      GoRoute(
        path: '/account/change-password',
        builder: (context, state) => const AccountChangePasswordScreen(),
      ),
      GoRoute(
        path: '/account/register',
        builder: (context, state) => const AccountRegisterScreen(),
      ),
      GoRoute(
        path: '/account/qr-scan',
        builder: (context, state) => const AccountQrScannerScreen(),
      ),
      GoRoute(
        path: '/admin',
        builder: (context, state) => const HomePage(initialTab: 3),
      ),
      GoRoute(path: '/admin/login', redirect: (context, state) => '/admin'),
      GoRoute(
        path: '/admin/register',
        builder: (context, state) => const AdminRegisterScreen(),
      ),
      GoRoute(
        path: '/admin/forgot-password',
        builder: (context, state) => const AdminForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/admin/reset-password',
        builder: (context, state) => AdminResetPasswordScreen(
          initialToken: state.uri.queryParameters['token'],
        ),
      ),
      GoRoute(
        path: '/admin/change-password',
        builder: (context, state) => const AdminChangePasswordScreen(),
      ),
      GoRoute(
        path: '/admin/qr-scan',
        builder: (context, state) => const AdminQrScannerScreen(),
      ),
    ],
    errorBuilder: (context, state) => const _NotFoundPage(),
  );
}

class _NotFoundPage extends StatelessWidget {
  const _NotFoundPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.background,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.explore_off_outlined,
                  color: context.palette.textSecondary,
                  size: 54,
                ),
                const SizedBox(height: 16),
                Text(
                  'No encontramos esta página.',
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () => context.go('/'),
                  child: const Text('Volver al inicio'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
