import 'package:anime_multi_platform/core/config/app_config.dart';
import 'package:anime_multi_platform/core/network/api_client.dart';
import 'package:anime_multi_platform/core/network/persistent_cookie_store.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RecordedRequest {
  const RecordedRequest({
    required this.method,
    required this.path,
    this.data,
    this.queryParameters,
  });

  final String method;
  final String path;
  final Object? data;
  final Map<String, dynamic>? queryParameters;
}

typedef FakeHandler = Object? Function(RecordedRequest request);

/// Cliente falso que evita red y cookies reales en los tests de repositorios.
class FakeApiClient extends ApiClient {
  FakeApiClient(super.config, super.cookies);

  final List<RecordedRequest> requests = [];
  final Map<String, FakeHandler> handlers = {};

  void on(String method, String path, FakeHandler handler) {
    handlers['$method $path'] = handler;
  }

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) {
    return _dispatch<T>('GET', path, null, queryParameters);
  }

  @override
  Future<Response<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) {
    return _dispatch<T>('POST', path, data, queryParameters);
  }

  @override
  Future<Response<T>> put<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) {
    return _dispatch<T>('PUT', path, data, queryParameters);
  }

  @override
  Future<Response<T>> delete<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) {
    return _dispatch<T>('DELETE', path, data, queryParameters);
  }

  Future<Response<T>> _dispatch<T>(
    String method,
    String path,
    Object? data,
    Map<String, dynamic>? queryParameters,
  ) async {
    final request = RecordedRequest(
      method: method,
      path: path,
      data: data,
      queryParameters: queryParameters,
    );
    requests.add(request);
    final handler = handlers['$method $path'];
    if (handler == null) {
      throw StateError('Sin handler para $method $path');
    }
    final result = handler(request);
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      data: result as T?,
      statusCode: 200,
    );
  }
}

Future<FakeApiClient> createFakeApiClient() async {
  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();
  final config = AppConfig.fromPreferences(preferences);
  return FakeApiClient(config, PersistentCookieStore(preferences));
}
