import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

import '../web/page.dart';

/// Cliente HTTP na web. O navegador já se identifica (acrescentar um User-Agent
/// faria quase todas as fontes recusarem o pedido) e só deixa ler a resposta de quem
/// autoriza outros sites. O acervo do Google autoriza em JSON, e não em Atom: aqui se
/// pede um e se entrega o outro, que é o que o app sabe ler. Que livro é um ISBN, ele só
/// diz como script ([WebPage.askScript]).
class AppHttpClient extends http.BaseClient {
  final http.Client _inner;
  AppHttpClient([http.Client? inner]) : _inner = inner ?? http.Client();

  /// Estes servidores mandam a imagem, mas não deixam outro site usá-la, e muitos livros
  /// brasileiros só têm capa neles. No Netlify, as do Google passam pelo endereço do
  /// próprio Biblio (web/_redirects). Fora dele, passam pelo wsrv.nl, um serviço público e
  /// de código aberto que busca a imagem e a entrega com a autorização. Ele recebe só o
  /// endereço da capa. Se ele não responder, o app segue para a próxima fonte.
  static final bool _netlify = Uri.base.host.endsWith('.netlify.app');
  static const _closed = ['books.google.com', 'www.google.com', 'books.googleusercontent.com', 'literaturaclassica.com.br', 'taglivros.com', 'midia.taglivros.com'];
  static const _relayHost = 'wsrv.nl';

  static bool _feed(Uri u) => u.host == 'books.google.com' && (u.path == '/books/feeds/volumes' || u.path.startsWith('/books/feeds/volumes/'));
  static bool _links(Uri u) => u.host == 'books.google.com' && u.queryParameters['jscmd'] == 'viewapi';

  static Uri route(Uri u) {
    if (!_closed.contains(u.host) || _feed(u) || _links(u)) return u;
    return _netlify && u.host == 'books.google.com' ? Uri.base.resolve('/_fontes/${u.host}${u.path}').replace(query: u.hasQuery ? u.query : null) : _relay(u);
  }

  static Uri _relay(Uri u) => Uri.https(_relayHost, '/', {'url': '${u.removeFragment()}'});

  /// Baixa uma capa. Endereço colado, arquivo importado ou servidor que manda para outro:
  /// se o navegador não deixar ler dali, tenta uma vez pelo mesmo desvio.
  static Future<http.Response> image(http.Client client, Uri u) async {
    try {
      return await client.get(u);
    } on http.ClientException {
      if (route(u) != u) rethrow; // já foi pelo desvio
      return client.get(_relay(u));
    }
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final u = request.url;
    if (_feed(u)) {
      final r = await _inner.send(http.Request('GET', u.replace(queryParameters: {...u.queryParameters, 'alt': 'json'})));
      if (r.statusCode != 200) return r;
      final body = utf8.encode(feedToAtom(utf8.decode(await r.stream.toBytes(), allowMalformed: true)));
      return http.StreamedResponse(Stream.value(body), 200, contentLength: body.length, request: request, headers: {'content-type': 'application/atom+xml; charset=utf-8'});
    }
    if (_links(u)) {
      final said = await WebPage.askScript(u.replace(queryParameters: {...u.queryParameters, 'callback': 'biblioOuve'}));
      if (said == null) throw http.ClientException('sem resposta', u);
      final body = utf8.encode(said);
      return http.StreamedResponse(Stream.value(body), 200, contentLength: body.length, request: request, headers: {'content-type': 'application/json; charset=utf-8'});
    }
    final to = route(u);
    if (to == u) return _inner.send(request);
    // Aqui só há consultas: nenhuma leva conteúdo.
    return _inner.send(http.Request(request.method, to)..headers.addAll(request.headers));
  }

  @override
  void close() => _inner.close();
}

/// A resposta em JSON do Google, no mesmo Atom que ele manda ao Android. Os nomes vêm
/// com cifrão (`dc$title`), e o texto, em `$t`. Vale para a lista da busca e para a
/// ficha de um livro só.
String feedToAtom(String json) {
  final all = jsonDecode(json) as Map, feed = all['feed'];
  final b = XmlBuilder();
  b.element('feed', attributes: {'xmlns': 'http://www.w3.org/2005/Atom', 'xmlns:dc': 'http://purl.org/dc/terms'}, nest: () {
    for (final e in (feed is Map ? feed['entry'] as List? : [?all['entry']]) ?? const []) {
      b.element('entry', nest: () {
        for (final MapEntry(:key, :value) in (e as Map).entries) {
          final name = '$key'.replaceFirst(r'$', ':');
          if (name != 'id' && name != 'link' && !name.startsWith('dc:')) continue;
          for (final x in value is List ? value : [value]) {
            if (x is! Map) continue;
            b.element(name, attributes: {
              for (final a in x.entries)
                if (a.key != r'$t' && a.value is String && !'${a.key}'.contains(r'$')) '${a.key}': a.value as String,
            }, nest: () => b.text('${x[r'$t'] ?? ''}'));
          }
        }
      });
    }
  });
  return b.buildDocument().toXmlString();
}
