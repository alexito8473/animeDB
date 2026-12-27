import 'package:anime_multi_platform/app/admin/admin_controller.dart';
import 'package:anime_multi_platform/core/network/api_exception.dart';
import 'package:anime_multi_platform/ui/data/models/admin/admin_models.dart';
import 'package:anime_multi_platform/ui/data/repositories/admin/admin_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAdminRepository extends Mock implements AdminRepository {}

void main() {
  late _MockAdminRepository repository;
  late AdminController controller;

  const session = AdminSession(
    id: 1,
    username: 'admin',
    email: 'admin@example.com',
    displayName: 'Admin',
    roleCode: 'SUPER_ADMIN',
    roleName: 'Superadministrador',
    roleLevel: 100,
    permissions: {'MEDIA_READ'},
    mustChangePassword: false,
  );
  const bootstrap = AdminBootstrapStatus(
    superAdminExists: true,
    primaryRegistered: true,
    primaryRegistrationOpen: false,
  );

  setUp(() {
    repository = _MockAdminRepository();
    controller = AdminController(repository);
  });

  test('restore carga sesión y estado de arranque', () async {
    when(() => repository.me()).thenAnswer((_) async => session);
    when(() => repository.bootstrapStatus()).thenAnswer((_) async => bootstrap);

    await controller.restore();

    expect(controller.isAuthenticated, isTrue);
    expect(controller.restoring, isFalse);
    expect(controller.bootstrap?.primaryRegistrationOpen, isFalse);
  });

  test('restore tolera la ausencia de sesión', () async {
    when(() => repository.me()).thenAnswer((_) async => null);
    when(
      () => repository.bootstrapStatus(),
    ).thenAnswer((_) async => bootstrap);

    await controller.restore();

    expect(controller.isAuthenticated, isFalse);
    expect(controller.restoring, isFalse);
  });

  test('login exitoso actualiza sesión y limpia errores', () async {
    when(
      () => repository.login(
        username: 'admin',
        password: 'clave',
        rememberMe: true,
      ),
    ).thenAnswer((_) async => session);

    final ok = await controller.login(username: 'admin', password: 'clave');

    expect(ok, isTrue);
    expect(controller.session?.roleCode, 'SUPER_ADMIN');
    expect(controller.busy, isFalse);
    expect(controller.error, isNull);
  });

  test('login fallido expone el mensaje del servidor', () async {
    when(
      () => repository.login(
        username: 'admin',
        password: 'mal',
        rememberMe: true,
      ),
    ).thenThrow(const ApiException('Usuario o contraseña incorrectos'));

    final ok = await controller.login(username: 'admin', password: 'mal');

    expect(ok, isFalse);
    expect(controller.error, 'Usuario o contraseña incorrectos');
    expect(controller.busy, isFalse);
  });

  test('logout limpia la sesión y expireSession reacciona a un 401', () async {
    when(() => repository.me()).thenAnswer((_) async => session);
    when(() => repository.bootstrapStatus()).thenAnswer((_) async => bootstrap);
    when(() => repository.logout()).thenAnswer((_) async {});
    await controller.restore();

    await controller.logout();
    expect(controller.isAuthenticated, isFalse);

    controller.expireSession();
    expect(controller.isAuthenticated, isFalse);
  });

  test('registerPrimary guarda la contraseña de un solo uso', () async {
    const admin = AdminUser(
      id: 1,
      username: 'admin',
      email: 'admin@example.com',
      displayName: 'Admin',
      roleCode: 'SUPER_ADMIN',
      roleName: 'Superadministrador',
      roleLevel: 100,
      active: true,
      mustChangePassword: true,
      failedLoginAttempts: 0,
    );
    when(
      () => repository.registerPrimary(
        token: 'token',
        username: 'admin',
        email: 'admin@example.com',
        displayName: 'Admin',
      ),
    ).thenAnswer(
      (_) async => const AdminOneTimePassword(
        admin: admin,
        password: 'temporal-123',
      ),
    );
    when(() => repository.bootstrapStatus()).thenAnswer((_) async => bootstrap);

    final ok = await controller.registerPrimary(
      token: 'token',
      username: 'admin',
      email: 'admin@example.com',
      displayName: 'Admin',
    );

    expect(ok, isTrue);
    expect(controller.lastOneTimePassword, 'temporal-123');
  });
}
