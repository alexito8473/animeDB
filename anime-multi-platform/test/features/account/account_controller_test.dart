import 'dart:async';

import 'package:anime_multi_platform/app/account/account_controller.dart';
import 'package:anime_multi_platform/core/network/api_exception.dart';
import 'package:anime_multi_platform/ui/data/models/account/account_models.dart';
import 'package:anime_multi_platform/ui/data/repositories/account/account_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAccountRepository extends Mock implements AccountRepository {}

void main() {
  late _MockAccountRepository repository;
  late AccountController controller;

  const session = AccountSession(id: 1, email: 'ana@example.com', name: 'Ana');

  setUp(() {
    repository = _MockAccountRepository();
    controller = AccountController(repository);
  });

  test('restore carga la sesión y desactiva el estado de restauración', () async {
    when(() => repository.me()).thenAnswer((_) async => session);

    await controller.restore();

    expect(controller.isAuthenticated, isTrue);
    expect(controller.restoring, isFalse);
    expect(controller.session?.displayName, 'Ana');
  });

  test('login guarda la sesión y notifica cambios', () async {
    when(
      () => repository.login(
        email: 'ana@example.com',
        password: 'secreto',
        rememberMe: true,
      ),
    ).thenAnswer((_) async => session);
    var notifications = 0;
    controller.addListener(() => notifications++);

    final ok = await controller.login(
      email: 'ana@example.com',
      password: 'secreto',
    );

    expect(ok, isTrue);
    expect(controller.isAuthenticated, isTrue);
    expect(controller.busy, isFalse);
    expect(controller.error, isNull);
    expect(notifications, greaterThanOrEqualTo(2));
  });

  test('login muestra el error legible y no deja busy colgado', () async {
    when(
      () => repository.login(
        email: 'ana@example.com',
        password: 'mal',
        rememberMe: true,
      ),
    ).thenThrow(const ApiException('Credenciales incorrectas', statusCode: 401));

    final ok = await controller.login(
      email: 'ana@example.com',
      password: 'mal',
    );

    expect(ok, isFalse);
    expect(controller.isAuthenticated, isFalse);
    expect(controller.error, 'Credenciales incorrectas');
    expect(controller.busy, isFalse);
  });

  test('logout limpia la sesión aunque el backend falle', () async {
    when(() => repository.me()).thenAnswer((_) async => session);
    when(() => repository.logout()).thenThrow(const ApiException('Sin red'));
    await controller.restore();

    await controller.logout();

    expect(controller.isAuthenticated, isFalse);
    expect(controller.error, 'Sin red');
  });

  test('expireSession olvida la sesión al recibir un 401', () async {
    when(() => repository.me()).thenAnswer((_) async => session);
    await controller.restore();
    expect(controller.isAuthenticated, isTrue);

    controller.expireSession();

    expect(controller.isAuthenticated, isFalse);
  });

  test('completeQrLogin adopta la sesión y gana a una restauración lenta', () async {
    final pendingMe = Completer<AccountSession?>();
    when(() => repository.me()).thenAnswer((_) => pendingMe.future);
    final restoring = controller.restore();

    controller.completeQrLogin(session);

    expect(controller.isAuthenticated, isTrue);
    expect(controller.restoring, isFalse);
    expect(controller.session?.email, 'ana@example.com');

    pendingMe.complete(null);
    await restoring;

    expect(controller.isAuthenticated, isTrue);
    expect(controller.session?.displayName, 'Ana');
  });

  test('markLibraryChanged incrementa la revisión de la biblioteca', () {
    final before = controller.libraryRevision;
    controller.markLibraryChanged();
    expect(controller.libraryRevision, before + 1);
  });

  test('una restauración lenta no pisa un login posterior', () async {
    final pendingMe = Completer<AccountSession?>();
    when(() => repository.me()).thenAnswer((_) => pendingMe.future);
    when(
      () => repository.login(
        email: 'ana@example.com',
        password: 'secreto',
        rememberMe: true,
      ),
    ).thenAnswer((_) async => session);

    final restoring = controller.restore();
    final ok = await controller.login(
      email: 'ana@example.com',
      password: 'secreto',
    );
    expect(ok, isTrue);
    expect(controller.isAuthenticated, isTrue);

    pendingMe.complete(null);
    await restoring;

    expect(controller.isAuthenticated, isTrue);
    expect(controller.session?.email, 'ana@example.com');
    expect(controller.restoring, isFalse);
  });

  test('expireSession durante restore cancela la restauración pendiente', () async {
    final pendingMe = Completer<AccountSession?>();
    when(() => repository.me()).thenAnswer((_) => pendingMe.future);
    var notifications = 0;
    controller.addListener(() => notifications++);

    final restoring = controller.restore();
    expect(controller.restoring, isTrue);
    expect(notifications, 1);

    controller.expireSession();
    expect(controller.restoring, isFalse);
    expect(notifications, 2);

    pendingMe.complete(session);
    await restoring;

    expect(controller.isAuthenticated, isFalse);
    expect(controller.restoring, isFalse);
  });
}
