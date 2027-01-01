import 'package:anime_multi_platform/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AppConfig.normalizeBaseUrl', () {
    test('añade http y la barra final', () {
      expect(
        AppConfig.normalizeBaseUrl('localhost:4000').toString(),
        'http://localhost:4000/',
      );
    });

    test('respeta https y rutas base', () {
      expect(
        AppConfig.normalizeBaseUrl('https://example.com/animedb').toString(),
        'https://example.com/animedb/',
      );
    });

    test('corrige un esquema sin barras', () {
      expect(
        AppConfig.normalizeBaseUrl('https:192.168.18.121:4000').toString(),
        'https://192.168.18.121:4000/',
      );
      expect(
        AppConfig.normalizeBaseUrl('https:/example.com/animedb').toString(),
        'https://example.com/animedb/',
      );
      expect(
        AppConfig.normalizeBaseUrl('HTTP:192.168.18.121:4000').toString(),
        'http://192.168.18.121:4000/',
      );
    });

    test('rechaza URLs vacías o inválidas', () {
      expect(() => AppConfig.normalizeBaseUrl('   '), throwsFormatException);
      expect(
        () => AppConfig.normalizeBaseUrl('ftp://servidor'),
        throwsFormatException,
      );
      expect(
        () => AppConfig.normalizeBaseUrl('http://'),
        throwsFormatException,
      );
    });
  });

  test('la URL por defecto apunta al backend local', () async {
    final preferences = await SharedPreferences.getInstance();
    final config = AppConfig.fromPreferences(preferences);

    expect(AppConfig.defaultApiBaseUrl, 'http://localhost:8080');
    expect(config.apiBaseUrl, 'http://localhost:8080/');
  });

  test('persiste la URL y resuelve rutas relativas', () async {
    final preferences = await SharedPreferences.getInstance();
    final config = AppConfig.fromPreferences(preferences);

    await config.updateBaseUrl('192.168.1.50:4000');

    final reloaded = AppConfig.fromPreferences(preferences);
    expect(reloaded.apiBaseUrl, 'http://192.168.1.50:4000/');
    expect(
      reloaded.resolveUrl('/api/images/9')?.toString(),
      'http://192.168.1.50:4000/api/images/9',
    );
    expect(
      reloaded.resolveUrl('api/images/9')?.toString(),
      'http://192.168.1.50:4000/api/images/9',
    );
    expect(
      reloaded.resolveUrl('https://cdn.example.com/poster.jpg')?.toString(),
      'https://cdn.example.com/poster.jpg',
    );
    expect(reloaded.resolveUrl(''), isNull);
    expect(reloaded.resolveUrl(null), isNull);
  });
}
