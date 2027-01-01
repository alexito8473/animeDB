import 'package:anime_multi_platform/ui/data/models/qr/qr_login_models.dart';
import 'package:anime_multi_platform/ui/data/repositories/admin/admin_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeApiClient client;
  late AdminRepository repository;

  setUp(() async {
    client = await createFakeApiClient();
    repository = AdminRepository(client);
  });

  test('bootstrapStatus interpreta el estado de registro primario', () async {
    client.on('GET', 'api/auth/bootstrap-status', (_) {
      return {
        'superAdminExists': false,
        'primaryRegistered': false,
        'primaryRegistrationOpen': true,
      };
    });

    final status = await repository.bootstrapStatus();

    expect(status.superAdminExists, isFalse);
    expect(status.primaryRegistered, isFalse);
    expect(status.primaryRegistrationOpen, isTrue);
  });

  test('login envía usuario normalizado y construye la sesión', () async {
    client.on('POST', 'api/auth/login', (_) {
      return {
        'id': 1,
        'username': 'admin',
        'email': 'admin@example.com',
        'displayName': 'Superadmin',
        'roleCode': 'SUPER_ADMIN',
        'roleName': 'Superadministrador',
        'roleLevel': 100,
        'permissions': ['MEDIA_READ', 'MEDIA_WRITE'],
        'mustChangePassword': true,
      };
    });

    final session = await repository.login(
      username: '  admin ',
      password: 'clave',
      rememberMe: true,
    );

    expect(session.username, 'admin');
    expect(session.can('MEDIA_WRITE'), isTrue);
    expect(session.can('ADMIN_DELETE'), isFalse);
    expect(session.mustChangePassword, isTrue);
    expect(client.requests.single.data, {
      'username': 'admin',
      'password': 'clave',
      'rememberMe': true,
    });
  });

  test('QR de administración: inicia, consulta y autoriza el ticket', () async {
    final code = List.filled(64, 'c').join();
    final qrData = 'animedb://auth/qr?type=admin&code=$code';
    client.on('POST', 'api/auth/qr/start', (_) {
      return {
        'ticket': 'ticket-admin',
        'claimToken': 'claim-admin',
        'qrData': qrData,
        'expiresAt': '2027-01-01T12:02:00Z',
        'pollIntervalMillis': 1200,
      };
    });

    final ticket = await repository.startQrLogin();

    expect(ticket.ticket, 'ticket-admin');
    expect(ticket.qrData, qrData);
    expect(ticket.pollInterval, const Duration(milliseconds: 1200));
    expect(client.requests.last.data, {'rememberMe': true});

    client.on('POST', 'api/auth/qr/poll', (_) {
      return {
        'status': 'CONFIRMED',
        'session': {
          'id': 1,
          'username': 'admin',
          'email': 'admin@example.com',
          'displayName': 'Superadmin',
          'roleCode': 'SUPER_ADMIN',
          'roleName': 'Superadministrador',
          'roleLevel': 100,
          'permissions': ['MEDIA_WRITE'],
          'mustChangePassword': false,
        },
        'expiresAt': '2027-01-01T12:02:00Z',
      };
    });

    final confirmed = await repository.pollQrLogin(ticket);

    expect(confirmed.status, QrLoginStatus.confirmed);
    expect(confirmed.session?.username, 'admin');
    expect(confirmed.session?.can('MEDIA_WRITE'), isTrue);
    expect(client.requests.last.data, {
      'ticket': 'ticket-admin',
      'claimToken': 'claim-admin',
    });

    client.on('POST', 'api/auth/qr/approve', (_) => {'ok': true});

    await repository.approveQrLogin(' $qrData ');

    expect(client.requests.last.data, {'qr': qrData});
  });

  test('me devuelve null si no hay sesión de administrador', () async {
    client.on('GET', 'api/auth/me', (_) => throw Exception('401'));

    expect(await repository.me(), isNull);
  });

  test('forgotPassword devuelve el mensaje del backend', () async {
    client.on('POST', 'api/auth/forgot-password', (_) {
      return {'message': 'Si el correo existe, recibirás un enlace.'};
    });

    final message = await repository.forgotPassword(' admin@example.com ');

    expect(message, 'Si el correo existe, recibirás un enlace.');
    expect(client.requests.single.data, {'email': 'admin@example.com'});
  });

  test('admins pagina y mapea la respuesta del backend', () async {
    client.on('GET', 'api/admin/admins', (_) {
      return {
        'content': [
          {
            'id': 2,
            'username': 'editor',
            'email': 'editor@example.com',
            'displayName': 'Editor',
            'roleCode': 'EDITOR',
            'roleName': 'Editor',
            'roleLevel': 50,
            'permissions': ['MEDIA_WRITE'],
            'active': true,
          },
        ],
        'totalElements': 1,
        'totalPages': 1,
        'number': 0,
        'size': 20,
      };
    });

    final page = await repository.admins(search: ' edi ', page: 0, size: 20);

    expect(page.content.single.username, 'editor');
    expect(page.totalElements, 1);
    expect(client.requests.single.queryParameters?['search'], 'edi');
  });
}
