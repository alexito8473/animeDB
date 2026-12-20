import 'package:dio/browser.dart';
import 'package:dio/dio.dart';

/// En web las cookies HttpOnly las gestiona el navegador. Es imprescindible
/// activar `withCredentials` para que se envíen y se guarden.
void configureHttpClient(Dio dio) {
  dio.httpClientAdapter = BrowserHttpClientAdapter()..withCredentials = true;
}
