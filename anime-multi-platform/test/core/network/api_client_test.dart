import 'dart:io';

import 'package:anime_multi_platform/core/config/app_config.dart';
import 'package:anime_multi_platform/core/network/api_client.dart';
import 'package:anime_multi_platform/core/network/persistent_cookie_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('envía los parámetros numéricos como texto', () async {
    final preferences = await SharedPreferences.getInstance();
    final config = AppConfig.fromPreferences(preferences);

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));

    Uri? received;
    server.listen((request) {
      received = request.uri;
      request.response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.json
        ..write('{"content":[],"totalElements":0}');
      request.response.close();
    });

    await config.updateBaseUrl('http://127.0.0.1:${server.port}');
    final client = ApiClient(config, PersistentCookieStore(preferences));

    final response = await client.get<Map<String, dynamic>>(
      'api/media',
      queryParameters: {'page': 0, 'size': 24, 'sort': 'title,asc'},
    );

    expect(response.statusCode, HttpStatus.ok);
    expect(received, isNotNull);
    expect(received!.path, '/api/media');
    expect(received!.queryParameters['page'], '0');
    expect(received!.queryParameters['size'], '24');
    expect(received!.queryParameters['sort'], 'title,asc');
  });

  test('omite los parámetros nulos', () async {
    final preferences = await SharedPreferences.getInstance();
    final config = AppConfig.fromPreferences(preferences);

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));

    Uri? received;
    server.listen((request) {
      received = request.uri;
      request.response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.json
        ..write('{"content":[]}');
      request.response.close();
    });

    await config.updateBaseUrl('http://127.0.0.1:${server.port}');
    final client = ApiClient(config, PersistentCookieStore(preferences));

    await client.get<Map<String, dynamic>>(
      'api/media',
      queryParameters: {'page': 0, 'format': null},
    );

    expect(received, isNotNull);
    expect(received!.queryParameters, {'page': '0'});
  });
}
