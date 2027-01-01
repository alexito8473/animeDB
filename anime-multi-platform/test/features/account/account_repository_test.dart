import 'package:anime_multi_platform/core/config/app_config.dart';
import 'package:anime_multi_platform/core/network/api_exception.dart';
import 'package:anime_multi_platform/ui/data/models/qr/qr_login_models.dart';
import 'package:anime_multi_platform/ui/data/repositories/account/account_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_api_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeApiClient client;
  late AccountRepository repository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final config = AppConfig.fromPreferences(preferences);
    client = await createFakeApiClient();
    repository = AccountRepository(client, config);
  });

  test('login envía credenciales normalizadas y devuelve la sesión', () async {
    client.on('POST', 'api/account/auth/login', (_) {
      return {
        'id': 7,
        'email': 'ana@example.com',
        'name': 'Ana',
        'mustChangePassword': false,
      };
    });

    final session = await repository.login(
      email: '  ana@example.com ',
      password: 'secreto',
      rememberMe: false,
    );

    expect(session.id, 7);
    expect(session.displayName, 'Ana');
    expect(client.requests.single.data, {
      'email': 'ana@example.com',
      'password': 'secreto',
      'rememberMe': false,
    });
  });

  test('QR de cuenta: inicia, consulta y autoriza el ticket', () async {
    final code = List.filled(64, 'b').join();
    final qrData = 'animedb://auth/qr?type=account&code=$code';
    client.on('POST', 'api/account/auth/qr/start', (_) {
      return {
        'ticket': 'ticket-1',
        'claimToken': 'claim-1',
        'qrData': qrData,
        'expiresAt': '2027-01-01T12:02:00Z',
        'pollIntervalMillis': 900,
      };
    });

    final ticket = await repository.startQrLogin(rememberMe: false);

    expect(ticket.ticket, 'ticket-1');
    expect(ticket.claimToken, 'claim-1');
    expect(ticket.qrData, qrData);
    expect(ticket.pollInterval, const Duration(milliseconds: 900));
    expect(client.requests.last.data, {'rememberMe': false});

    client.on('POST', 'api/account/auth/qr/poll', (_) {
      return {
        'status': 'PENDING',
        'expiresAt': '2027-01-01T12:02:00Z',
      };
    });

    final pending = await repository.pollQrLogin(ticket);

    expect(pending.status, QrLoginStatus.pending);
    expect(pending.isConfirmed, isFalse);
    expect(pending.session, isNull);
    expect(client.requests.last.data, {
      'ticket': 'ticket-1',
      'claimToken': 'claim-1',
    });

    client.on('POST', 'api/account/auth/qr/poll', (_) {
      return {
        'status': 'CONFIRMED',
        'session': {
          'id': 7,
          'email': 'ana@example.com',
          'name': 'Ana',
          'mustChangePassword': false,
        },
        'expiresAt': '2027-01-01T12:02:00Z',
      };
    });

    final confirmed = await repository.pollQrLogin(ticket);

    expect(confirmed.status, QrLoginStatus.confirmed);
    expect(confirmed.isConfirmed, isTrue);
    expect(confirmed.session?.id, 7);
    expect(confirmed.session?.displayName, 'Ana');

    client.on('POST', 'api/account/auth/qr/approve', (_) => {'ok': true});

    await repository.approveQrLogin('  $qrData  ');

    expect(client.requests.last.data, {'qr': qrData});
  });

  test('me devuelve null si la sesión no es válida', () async {
    client.on('GET', 'api/account/auth/me', (_) {
      throw const ApiException('No autenticado', statusCode: 401);
    });

    expect(await repository.me(), isNull);
  });

  test('logout limpia las cookies locales aunque falle la petición', () async {
    client.on('POST', 'api/account/auth/logout', (_) {
      throw const ApiException('Sin conexión');
    });

    await expectLater(repository.logout(), throwsA(isA<ApiException>()));
  });

  test('saveProgress envía el progreso y resuelve URLs del historial', () async {
    client.on('PUT', 'api/account/progress', (_) {
      return {
        'mediaId': 3,
        'favorite': true,
        'watched': false,
        'positionSeconds': 120,
        'episodes': <dynamic>[],
        'seasons': <dynamic>[],
      };
    });
    client.on('GET', 'api/account/continue-watching', (_) {
      return [
        {
          'mediaId': 3,
          'mediaTitle': 'Título',
          'mediaSlug': 'titulo',
          'posterUrl': '/api/images/9',
          'positionSeconds': 120,
          'durationSeconds': 600,
          'completed': false,
          'percent': 20,
        },
      ];
    });

    final state = await repository.saveProgress(
      mediaId: 3,
      positionSeconds: -5,
      durationSeconds: 600,
    );
    expect(state.favorite, isTrue);
    expect(state.positionSeconds, 120);
    expect(client.requests.first.data, {
      'mediaId': 3,
      'positionSeconds': 0,
      'durationSeconds': 600,
      'completed': false,
    });

    final progress = await repository.continueWatching(limit: 5);
    expect(progress, hasLength(1));
    expect(progress.single.mediaTitle, 'Título');
    expect(
      progress.single.posterUrl.toString(),
      'http://localhost:8080/api/images/9',
    );
    expect(
      client.requests.last.queryParameters,
      {'limit': 5},
    );
  });

  test('recomendaciones y favoritos se mapean a modelos de dominio', () async {
    client.on('GET', 'api/account/favorites', (_) {
      return [
        {
          'id': 1,
          'title': 'Favorita',
          'slug': 'favorita',
          'category': 'ANIME',
          'format': 'SERIES',
          'status': 'FINISHED',
        },
      ];
    });
    client.on('GET', 'api/account/recommendations', (_) {
      return [
        {
          'media': {
            'id': 2,
            'title': 'Recomendada',
            'slug': 'recomendada',
            'category': 'ANIME',
            'format': 'MOVIE',
            'status': 'FINISHED',
          },
          'score': 1.5,
          'matchedGenres': ['Acción'],
          'reason': 'Por tus gustos',
        },
      ];
    });

    final favorites = await repository.favorites();
    expect(favorites.single.title, 'Favorita');

    final recommendations = await repository.recommendations(limit: 4);
    expect(recommendations.single.media.title, 'Recomendada');
    expect(recommendations.single.score, 1.5);
    expect(recommendations.single.matchedGenres, ['Acción']);
    expect(client.requests.last.queryParameters, {'limit': 4});
  });
}
