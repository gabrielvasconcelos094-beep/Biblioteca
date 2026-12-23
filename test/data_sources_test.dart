// "Fontes de dados": o teste de cada fonte e a chave do Google Books.
import 'dart:async';
import 'dart:convert';

import 'package:biblioteca/core/prefs.dart';
import 'package:biblioteca/features/add_book/add_book_sheet.dart';
import 'package:biblioteca/features/settings/data_sources_page.dart';
import 'package:book_lookup/book_lookup.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isbn_core/isbn_core.dart';

import 'support/screens.dart';

const _invalid = '{"error":{"code":400,"details":[{"reason":"API_KEY_INVALID"}]}}';

void main() {
  testWidgets('cada fonte diz como respondeu, com o seu livro de teste', (t) async {
    final slow = Completer<ProviderResult>();
    final brasil = FakeSource.found('brasil_api');
    final s = await Screens.open(t, sample: false, sources: [
      brasil,
      FakeSource.gives('open_library', const ProviderNotFound('open_library')),
      FakeSource.gives('mercado_editorial', const ProviderRateLimited('mercado_editorial', retryAfter: Duration(minutes: 5))),
      FakeSource.gives('dnb', const ProviderNetworkError('dnb', 'tempo esgotado')),
      FakeSource.gives('bnf', const ProviderParseError('bnf', 'HTTP 418')),
      FakeSource('k10plus', (_, _) => slow.future),
    ]);
    await s.show(t, const DataSourcesPage());
    expect(find.text('Perguntando a cada uma…'), findsOneWidget);
    expect(find.text('Perguntando…'), findsOneWidget, reason: 'só a que ainda não respondeu');
    expect(find.textContaining(RegExp(r'^Respondeu em [\d,a-z ]+ s$')), findsOneWidget);
    expect(find.textContaining('mas não achou o livro do teste'), findsOneWidget);
    expect(find.text('Pediu para esperar 5 min'), findsOneWidget);
    expect(find.text('Não respondeu'), findsOneWidget);
    expect(find.text('Respondeu de um jeito que o app não entende'), findsOneWidget);
    expect(brasil.asked, ['9788545702870']);
    expect(find.textContaining('chave'), findsNothing, reason: 'sem o Google entre as fontes, nada de chave');

    slow.complete(const ProviderNotFound('k10plus'));
    await s.settle(t);
    expect(find.text('3 de 6 estão respondendo.'), findsOneWidget);
    await t.tap(find.byTooltip('Testar de novo'));
    await s.settle(t);
    expect(brasil.asked, hasLength(2));
    await s.close(t);
  });

  testWidgets('a chave é conferida antes de valer, e dá para tirar', (t) async {
    final keys = <String?>[];
    final client = MockClient((r) async {
      final k = r.url.queryParameters['key'];
      keys.add(k);
      return k == 'AIza-certa-9XYZ' ? http.Response('{"totalItems":1}', 200) : http.Response(_invalid, 400);
    });
    late final Screens s;
    s = await Screens.open(t, sample: false, sources: [
      GoogleBooksProvider(client, apiKeyProvider: () => s.store.googleBooksKey),
      FakeSource.found('open_library'),
    ]);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform,
        (c) async => c.method == 'Clipboard.getData' ? {'text': ' AIza-certa-9XYZ\n'} : null);
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

    await s.show(t, const DataSourcesPage());
    expect(find.text('O Google Books precisa de uma chave'), findsOneWidget);
    expect(find.text('Sem chave, fica de fora das buscas'), findsOneWidget);
    expect(find.text('Todas estão respondendo.'), findsOneWidget, reason: 'a que está sem chave não conta como falha');
    expect(keys, isEmpty);

    await t.tap(find.text('Criar ou colar a chave'));
    await s.settle(t);
    await t.ensureVisible(find.byType(TextField));
    await t.enterText(find.byType(TextField), 'errada');
    await t.pump();
    await t.ensureVisible(find.text('Conferir e salvar'));
    await t.pump();
    await t.tap(find.text('Conferir e salvar'));
    await s.settle(t);
    expect(find.textContaining('O Google não reconhece esta chave'), findsOneWidget);
    expect(s.store.googleBooksKey, isEmpty, reason: 'chave errada não é gravada');

    await t.ensureVisible(find.byTooltip('Colar'));
    await t.pump();
    await t.tap(find.byTooltip('Colar'));
    await t.pump();
    expect(find.textContaining('O Google não reconhece esta chave'), findsNothing);
    await t.ensureVisible(find.text('Conferir e salvar'));
    await t.pump();
    await t.tap(find.text('Conferir e salvar'));
    await s.settle(t, 8);
    expect(s.store.googleBooksKey, 'AIza-certa-9XYZ');
    expect(find.text('Chave do Google Books em uso'), findsOneWidget);
    expect(find.textContaining('Termina em 9XYZ.'), findsOneWidget);
    expect(find.text('Todas estão respondendo.'), findsOneWidget);

    await t.tap(find.text('Remover'));
    await s.settle(t);
    expect(s.store.googleBooksKey, isEmpty);
    await t.tap(find.text('Desfazer'));
    await s.settle(t);
    expect(s.store.googleBooksKey, 'AIza-certa-9XYZ');
    await t.pump(const Duration(seconds: 8));
    await s.close(t);
  });

  testWidgets('livro não encontrado: lembra da chave ali mesmo e refaz a busca depois de salvar', (t) async {
    const book = '{"items":[{"volumeInfo":{"title":"O Cortiço","authors":["Aluísio Azevedo"],"pageCount":304,'
        '"industryIdentifiers":[{"type":"ISBN_13","identifier":"9788535914849"}]}}]}';
    late final Screens s;
    s = await Screens.open(t, sample: false, sources: [
      GoogleBooksProvider(
        MockClient((r) async => http.Response.bytes(utf8.encode(r.url.queryParameters['key'] == 'boa' ? book : '{}'),
            r.url.queryParameters['key'] == 'boa' ? 200 : 429)),
        apiKeyProvider: () => s.store.googleBooksKey,
      ),
      FakeSource.gives('open_library', const ProviderNotFound('open_library')),
    ]);
    await s.show(
      t,
      Scaffold(
        body: Builder(
          builder: (c) => Center(
            child: FilledButton(
              onPressed: () => showAddBookSheet(c, (parseManual('9788535914849') as IsbnAccepted).isbn),
              child: const Text('Adicionar'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Adicionar'));
    await s.settle(t, 8);
    expect(find.textContaining('O Google Books ficou de fora desta busca'), findsOneWidget);
    await s.shot(t, 'cadastro_sem_chave');
    await t.ensureVisible(find.text('Como criar a chave'));
    await t.pump();
    await t.tap(find.text('Como criar a chave'));
    await s.settle(t);
    await t.ensureVisible(find.byType(TextField));
    await t.enterText(find.byType(TextField), 'boa');
    await t.pump();
    await t.ensureVisible(find.text('Conferir e salvar'));
    await t.pump();
    await t.tap(find.text('Conferir e salvar'));
    await s.settle(t, 12);
    await s.shot(t, 'cadastro_com_chave');
    expect(find.textContaining('O Google Books ficou de fora'), findsNothing);
    expect(find.text('O Cortiço'), findsWidgets, reason: 'achou o livro sem a pessoa pedir de novo');
    await t.pump(const Duration(seconds: 6));
    await s.close(t);
  });

  testWidgets('o lembrete da chave pode ser dispensado de vez', (t) async {
    late final Screens s;
    s = await Screens.open(t, sample: false, sources: [
      GoogleBooksProvider(MockClient((_) async => http.Response('{}', 429)), apiKeyProvider: () => s.store.googleBooksKey),
    ]);
    await s.show(t, Scaffold(body: GoogleKeyHint(onSaved: () {})));
    expect(find.text('Como criar a chave'), findsOneWidget);
    await t.tap(find.byTooltip('Não mostrar mais'));
    await s.settle(t);
    expect(find.text('Como criar a chave'), findsNothing);
    await s.close(t);
  });

  testWidgets('sem resposta do Google dá para salvar assim mesmo', (t) async {
    late final Screens s;
    s = await Screens.open(t, sample: false, sources: [
      GoogleBooksProvider(MockClient((_) async => throw http.ClientException('sem rede')), apiKeyProvider: () => s.store.googleBooksKey),
    ]);
    await s.show(t, const GoogleKeyPage());
    expect(find.text('Salvar sem conferir'), findsNothing);
    await t.ensureVisible(find.byType(TextField));
    await t.enterText(find.byType(TextField), 'AIza-qualquer');
    await t.pump();
    await t.ensureVisible(find.text('Conferir e salvar'));
    await t.pump();
    await t.tap(find.text('Conferir e salvar'));
    await s.settle(t);
    await t.ensureVisible(find.text('Salvar sem conferir'));
    await t.pump();
    await t.tap(find.text('Salvar sem conferir'));
    await s.settle(t);
    expect(s.store.googleBooksKey, 'AIza-qualquer');
    await t.pump(const Duration(seconds: 6));
    await s.close(t);
  });
}
