import '../network/api_exception.dart';

String messageFromError(Object error) {
  if (error is ApiException) {
    return error.message;
  }

  final text = error.toString();
  if (text.startsWith('Exception: ')) {
    return text.substring('Exception: '.length);
  }
  if (text == 'Exception' || text.isEmpty) {
    return 'Ha ocurrido un error inesperado.';
  }
  return text;
}
