import 'package:anime_multi_platform/core/network/persistent_cookie_store.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Response<dynamic> _response(Uri uri, List<String> setCookies) {
  return Response<dynamic>(
    requestOptions: RequestOptions(path: uri.toString()),
    headers: Headers.fromMap({'set-cookie': setCookies}),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences preferences;
  late PersistentCookieStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    store = PersistentCookieStore(preferences);
  });

  test('guarda cookies y las envía solo al host, ruta y esquema válidos', () async {
    final loginUri = Uri.parse('http://localhost:4000/api/account/auth/login');
    await store.saveFromResponse(
      _response(loginUri, [
        'ANIMEDB_ACCOUNT_SESSION=abc; Path=/; HttpOnly; SameSite=Lax',
      ]),
    );
    await store.saveFromResponse(
      _response(loginUri, ['secure=1; Path=/; Secure']),
    );
    await store.saveFromResponse(
      _response(loginUri, ['api_only=1; Path=/api']),
    );

    final apiHeader = store.headerFor(
      Uri.parse('http://localhost:4000/api/account/summary'),
    );
    expect(apiHeader, contains('ANIMEDB_ACCOUNT_SESSION=abc'));
    expect(apiHeader, contains('api_only=1'));
    expect(apiHeader, isNot(contains('secure=1')));

    // La cookie Secure solo viaja por HTTPS.
    final httpsHeader = store.headerFor(
      Uri.parse('https://localhost:4000/api/account/summary'),
    );
    expect(httpsHeader, contains('secure=1'));

    // /api no debe coincidir con /api2.
    expect(
      store.headerFor(Uri.parse('http://localhost:4000/api2/media')),
      isNot(contains('api_only=1')),
    );
    // Otro host no recibe cookies de host.
    expect(
      store.headerFor(Uri.parse('http://192.168.1.40:4000/api/media')),
      isNull,
    );
  });

  test('respeta el atributo Domain con límites de etiqueta', () async {
    await store.saveFromResponse(
      _response(Uri.parse('https://api.example.com/login'), [
        'SESSION=1; Domain=example.com; Path=/',
      ]),
    );
    expect(
      store.headerFor(Uri.parse('https://www.example.com/api')),
      contains('SESSION=1'),
    );
    expect(
      store.headerFor(Uri.parse('https://notexample.com/api')),
      isNull,
    );
    await store.saveFromResponse(
      _response(Uri.parse('https://api.example.com/login'), [
        'EVIL=1; Domain=other.com; Path=/',
      ]),
    );
    expect(
      store.headerFor(Uri.parse('https://api.example.com/api')),
      isNot(contains('EVIL=1')),
    );
  });

  test('elimina cookies con Max-Age=0 y persiste el estado', () async {
    final uri = Uri.parse('http://localhost:4000/api/account/auth/login');
    await store.saveFromResponse(
      _response(uri, ['SESSION=1; Path=/; Max-Age=3600']),
    );
    expect(store.headerFor(uri), 'SESSION=1');

    final reloaded = PersistentCookieStore(preferences);
    expect(reloaded.headerFor(uri), 'SESSION=1');

    await reloaded.saveFromResponse(
      _response(uri, ['SESSION=; Path=/; Max-Age=0']),
    );
    expect(reloaded.headerFor(uri), isNull);
    expect(PersistentCookieStore(preferences).headerFor(uri), isNull);
  });

  test('distingue cookies con el mismo nombre y distintas rutas', () async {
    final uri = Uri.parse('http://localhost:4000/api/account/login');
    await store.saveFromResponse(_response(uri, ['token=root; Path=/']));
    await store.saveFromResponse(_response(uri, ['token=api; Path=/api']));

    final header = store.headerFor(Uri.parse('http://localhost:4000/api/x'))!;
    expect(header, 'token=api; token=root');

    await store.removeAll({'token'});
    expect(
      store.headerFor(Uri.parse('http://localhost:4000/api/x')),
      isNull,
    );
  });
}
