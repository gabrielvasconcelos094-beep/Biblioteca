import 'package:http/http.dart' as http;

/// Cliente HTTP do app: identifica o aplicativo (as fontes públicas pedem isso)
/// sem enviar nada sobre quem o usa.
class AppHttpClient extends http.BaseClient {
  final http.Client _inner;
  AppHttpClient([http.Client? inner]) : _inner = inner ?? http.Client();

  static const userAgent = 'BibliotecaApp/1.8 (Android; catalogo pessoal de livros)';

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.putIfAbsent('User-Agent', () => userAgent);
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}
