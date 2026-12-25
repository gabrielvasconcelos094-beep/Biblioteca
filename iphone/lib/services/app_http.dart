import 'package:http/http.dart' as http;

/// Cliente HTTP na web. O navegador já se identifica (acrescentar um User-Agent
/// faria quase todas as fontes recusarem o pedido) e só deixa ler a resposta de quem
/// autoriza outros sites. As fontes que não autorizam passam pelo endereço do
/// próprio Biblio (web/_redirects).
class AppHttpClient extends http.BaseClient {
  final http.Client _inner;
  AppHttpClient([http.Client? inner]) : _inner = inner ?? http.Client();

  static const _through = {'books.google.com', 'sru.k10plus.de'};

  static Uri route(Uri u) => _through.contains(u.host)
      ? Uri.base.resolve('/_fontes/${u.host}${u.path}').replace(query: u.hasQuery ? u.query : null)
      : u;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    final to = route(request.url);
    if (to == request.url) return _inner.send(request);
    // Aqui só há consultas: nenhuma leva conteúdo.
    return _inner.send(http.Request(request.method, to)..headers.addAll(request.headers));
  }

  @override
  void close() => _inner.close();
}
