import 'package:dio/dio.dart';

/// En plataformas nativas Dio usa su adaptador de E/S por defecto.
void configureHttpClient(Dio dio) {
  // Sin cambios: las cookies se gestionan con PersistentCookieStore.
}
