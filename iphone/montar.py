#!/usr/bin/env python3
"""Monta a versão do Biblio para iPhone a partir do código do app Android.

Uso: python3 iphone/montar.py [--destino PASTA] [--so-codigo]

O app Android não é tocado: o código é copiado para fora do projeto e só a cópia
muda. As peças que o navegador faz de outro jeito estão em iphone/lib; as pequenas
diferenças, em trocar(), aqui embaixo. Se um trecho que esta receita espera mudou no
app Android, ela para e diz qual foi.
"""
import argparse
import hashlib
import json
import pathlib
import re
import shutil
import subprocess
import sys
import urllib.request

AQUI = pathlib.Path(__file__).resolve().parent
RAIZ = AQUI.parent

# Versões e impressões digitais do que vem de fora. O sqlite3.wasm tem de ser da
# mesma versão do pacote sqlite3 em pubspec.lock.
SQLITE = '2.9.4'
NPM = {
    'zxing-wasm': ('3.1.6', {'dist/iife/reader/index.js': 'zxing.js', 'dist/reader/zxing_reader.wasm': 'zxing_reader.wasm', 'LICENSE': 'zxing-LICENSE.txt'}),
    'tesseract.js': ('6.0.1', {'dist/tesseract.min.js': 'tesseract.js', 'dist/worker.min.js': 'tesseract-worker.js', 'LICENSE.md': 'tesseract-LICENSE.txt'}),
    'tesseract.js-core': ('6.0.0', {n: f'nucleo/{n}' for n in ('tesseract-core-simd-lstm.wasm.js', 'tesseract-core-lstm.wasm.js')}),
    '@tesseract.js-data/por': ('1.0.0', {'4.0.0_best_int/por.traineddata.gz': 'idiomas/por.traineddata.gz'}),
    '@tesseract.js-data/eng': ('1.0.0', {'4.0.0_best_int/eng.traineddata.gz': 'idiomas/eng.traineddata.gz'}),
}

faltas = []


class Arquivo:
    """Um arquivo da cópia, com trocas que precisam acontecer."""

    def __init__(self, destino, nome):
        self.nome, self.caminho = nome, destino / nome
        self.texto = self.caminho.read_text()

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.caminho.write_text(self.texto)

    def troca(self, de, para, vezes=1):
        n = self.texto.count(de)
        if n != vezes:
            faltas.append(f'{self.nome}: esperava {vezes}, achei {n}: {de.strip().splitlines()[0][:90]}')
        self.texto = self.texto.replace(de, para)

    def corta(self, de, ate, para=''):
        """Do começo de [de] até o começo de [ate], que fica."""
        a = self.texto.find(de)
        b = self.texto.find(ate, a + 1) if a >= 0 else -1
        if b < 0:
            faltas.append(f'{self.nome}: não achei o trecho de "{de.strip()[:50]}" a "{ate.strip()[:50]}"')
            return
        self.texto = self.texto[:a] + para + self.texto[b:]


def copiar(destino):
    destino.mkdir(parents=True, exist_ok=True)
    for nome in ('lib', 'assets', 'packages'):
        shutil.rmtree(destino / nome, ignore_errors=True)
        shutil.copytree(RAIZ / nome, destino / nome, ignore=shutil.ignore_patterns('.dart_tool', 'build'))
    for nome in ('pubspec.yaml', 'pubspec.lock'):
        shutil.copy(RAIZ / nome, destino / nome)
    shutil.copytree(AQUI / 'lib', destino / 'lib', dirs_exist_ok=True)
    shutil.rmtree(destino / 'web', ignore_errors=True)
    shutil.copytree(AQUI / 'web', destino / 'web')


# Bibliotecas que só existem no Android, e o que entra no lugar.
IMPORTS = {
    "'dart:io'": 'web/io.dart',
    "'dart:isolate'": 'web/isolate.dart',
    "'package:path_provider/path_provider.dart'": 'web/path_provider.dart',
}


def trocar(destino):
    lib = destino / 'lib'
    for f in lib.rglob('*.dart'):
        if (lib / 'web') in f.parents:
            continue
        s = f.read_text()
        acima = '../' * (len(f.relative_to(lib).parts) - 1)
        for de, para in IMPORTS.items():
            s = s.replace(f'import {de};', f"import '{acima}{para}';")
        if 'Image.file(' in s:
            s = s.replace('Image.file(', 'diskImage(')
            s = re.sub(r"(?m)^import 'package:flutter/material.dart';$", lambda m: f"{m[0]}\nimport '{acima}web/disk_image.dart';", s, count=1)
        f.write_text(s)

    A = lambda nome: Arquivo(destino, nome)

    with A('pubspec.yaml') as f:
        for pacote in ('app_settings', 'share_plus', 'path_provider', 'device_info_plus', 'sqlite3_flutter_libs', 'local_auth',
                       'flutter_local_notifications', 'file_picker', 'timezone', 'flutter_timezone'):
            f.texto, n = re.subn(rf'(?m)^  {pacote}:.*\n', '', f.texto)
            if n != 1:
                faltas.append(f'pubspec.yaml: {pacote} não está mais lá')
        f.troca('  provider: ^6.1.6\n', '  provider: ^6.1.6\n  web: ^1.1.1\n  typed_data: ^1.4.0\n')
        # No Android a letra vem do sistema; aqui precisa vir junto.
        f.troca('  fonts:\n    - family: Literata\n', '''  fonts:
    - family: Roboto
      fonts:
        - asset: assets/fonts/Roboto-Regular.ttf
        - asset: assets/fonts/Roboto-Italic.ttf
          style: italic
        - asset: assets/fonts/Roboto-Medium.ttf
          weight: 500
        - asset: assets/fonts/Roboto-Bold.ttf
          weight: 700
        - asset: assets/fonts/Roboto-Black.ttf
          weight: 900
    - family: Literata
''')

    with A('lib/main.dart') as f:
        f.troca("import 'services/notifications.dart';\n", "import 'services/notifications.dart';\nimport 'web/page.dart';\nimport 'web/sqlite.dart';\n")
        f.troca("  WidgetsFlutterBinding.ensureInitialized();\n", "  WidgetsFlutterBinding.ensureInitialized();\n  if (!_open && !await WebPage.start()) return;\n  _open = true;\n")
        f.troca('Future<void> main() async {', '/// O armazenamento já está aberto ([main] roda de novo depois de uma recuperação).\nbool _open = false;\n\nFuture<void> main() async {')
        f.troca('          recovery.setAside();\n',
                "          await WebSqlite.setAside(recovery.database.path.replaceFirst('.sqlite', '-guardada-${DateTime.now().millisecondsSinceEpoch}.sqlite'));\n")
        f.troca('    runApp(MaterialApp(\n', '    runApp(SafeEdges(child: MaterialApp(\n')
        f.troca('      ),\n    ));\n    return;\n', '      ),\n    )));\n    return;\n')
        f.troca('    child: const LockBackGuard(child: BibliotecaApp()),\n', '    child: const LockBackGuard(child: SafeEdges(child: BibliotecaApp())),\n')

    # ── dados ──────────────────────────────────────────────────────────────
    with A('lib/data/app_database.dart') as f:
        f.troca("import 'package:drift/native.dart';\n", '')
        f.troca("import '../web/io.dart';\n", '')
        f.troca("import '../web/path_provider.dart';\n", "import '../web/sqlite.dart';\n")
        f.troca("import 'package:path/path.dart' as p;\n", '')
        f.troca("import 'package:sqlite3/sqlite3.dart' show Database;\n", '')
        f.corta('  /// SQLite embarcado', '  static const currentVersion',
                '  static QueryExecutor _openOnDevice() => DatabaseConnection.delayed(WebSqlite.open(currentVersion).then(DatabaseConnection.new));\n\n')
    with A('lib/services/recovery.dart') as f:
        f.corta('  /// Tira do caminho o banco', '\n}\n', '')
    with A('lib/services/import/bookmory_reader.dart') as f:
        f.troca("import 'package:sqlite3/sqlite3.dart' as sql;\n", "import '../../web/sqlite.dart';\n")
        f.troca('sql.sqlite3.open(path, mode: sql.OpenMode.readOnly)', 'WebSqlite.openBytes(File(path).readAsBytesSync())')
    with A('lib/services/backup.dart') as f:
        f.troca("import 'package:archive/archive_io.dart';\n", "import 'package:archive/archive.dart';\n")
        f.troca("    'dev_mode',\n", "    'dev_mode',\n    'copia_fora_depois',\n")
        f.corta('    await Isolate.run(() async {\n      final json', '    return File(tmp).rename(out);', '''    await Isolate.run(() async {
      final json = utf8.encode(jsonEncode(data));
      final zip = Archive()..addFile(ArchiveFile.bytes('biblioteca.json', json));
      for (final e in files.entries) {
        // imagens já são comprimidas: só guardar
        zip.addFile(ArchiveFile.bytes('covers/${e.key}', await File(e.value).readAsBytes())..compression = CompressionType.none);
      }
      await File(tmp).writeAsBytes(ZipEncoder().encodeBytes(zip));
      // Confere o que ficou guardado antes de dar a cópia por feita: é por causa dela
      // que as mais antigas vão ser apagadas.
      final z = ZipDecoder().decodeBytes(await File(tmp).readAsBytes(), verify: true);
      final main = z.findFile('biblioteca.json')?.content;
      final missing = files.keys.where((k) => z.findFile('covers/$k') == null);
      if (main == null || sha1.convert(main) != sha1.convert(json) || missing.isNotEmpty) {
        throw const FileSystemException('A cópia de segurança saiu incompleta.');
      }
    });
''')
        f.corta('      await for (final f in staging.list()) {\n        final to = covers.resolve(p.basename(f.path));', '      await staging.delete(recursive: true);\n    } on FileSystemException',
                '      await Disk.moveAll({for (final f in staging.listSync()) f.path: covers.resolve(p.basename(f.path)).path});\n')
    with A('lib/services/auto_backup.dart') as f:
        # Aqui a restauração é mais lenta: a cópia do dia espera ela terminar.
        f.troca('    if (!enabled || !store.loaded', '    if (_restoring || !enabled || !store.loaded')
        f.troca('  Future<void> restore(BackupContent c) async {\n    await protect(BackupReason.restore);\n    await service.restore(c);\n    await store.reload();\n',
                '''  bool _restoring = false;
  Future<void> restore(BackupContent c) async {
    _restoring = true;
    try {
      await protect(BackupReason.restore);
      await service.restore(c);
      await store.reload();
    } finally {
      _restoring = false;
    }
''')
        f.troca('AppLifecycleState.paused', 'AppLifecycleState.hidden')
        f.corta('      final copied = await Device.copyToDownloads', "      await store.putSetting('auto_backup_print'")
        f.troca("      await store.putSetting('auto_backup_downloads', copied ? '1' : '0');\n", '')
        f.troca("import 'device.dart';\n", '')
    with A('lib/features/notes/note_edit_page.dart') as f:
        f.troca('AppLifecycleState.paused', 'AppLifecycleState.hidden')

    # ── aparelho ───────────────────────────────────────────────────────────
    with A('lib/services/device.dart') as f:
        f.troca("import '../domain/page_text.dart';\n", "import '../domain/page_text.dart';\nimport '../web/page.dart';\n")
        f.troca("  static const _c = MethodChannel('br.app.biblioteca/device');\n\n", '')
        f.corta('  static Future<T?> _call<T>', '  /// Versão instalada', '''  /// O que o iPhone não oferece a um app da web: nada acontece.
  static Future<T?> _call<T>(String method, [Object? args]) async => null;

''')
        f.troca("static Future<String?> version() => _call<String>('version');", "static Future<String?> version() async => const String.fromEnvironment('VERSAO');")
        f.troca("static Future<void> keepScreenOn(bool on) => _call<void>('keepOn', on);", 'static Future<void> keepScreenOn(bool on) async => WebPage.keepOn(on);')
        f.troca("static Future<void> beep() => _call<void>('beep');", 'static Future<void> beep() async => WebPage.beep();')
        f.troca("static Future<bool> openUrl(String url) async => await _call<bool>('openUrl', url) ?? false;", 'static Future<bool> openUrl(String url) async => WebPage.openUrl(url);')
        f.troca("await _call<Map<Object?, Object?>>('readText', path)", 'await WebPage.readText(path)')
        f.troca('r[\'boxes\']! as List<int>', "(r['boxes']! as List).cast<int>()")
        f.corta('  static void onTimerTap', '  /// Dados do widget', '  static void onTimerTap(Future<void> Function() job) {}\n\n')
        f.troca("import 'package:flutter/services.dart';\n", "import 'dart:ui';\n")
    with A('lib/services/launch_actions.dart') as f:
        f.corta('  static const _channel', '  void open(String? target)', '  Future<void> attach() async {}\n\n')
        f.troca("import 'package:flutter/services.dart';\n", '')
    with A('lib/services/notifications.dart') as f:
        # O iPhone não deixa um app da web agendar avisos no próprio aparelho.
        f.corta('/// Lembrete diário, avisos de devolução', '/// Próximo lembrete', '''/// Sem avisos agendados nesta versão: o iPhone não os oferece a um app da web. O
/// cronômetro conta pela hora em que começou, e segue certo com o app fechado.
class NotificationService {
  void Function(String target)? onOpen;
  Future<bool> requestPermission() async => false;
  Future<void> sync(LibraryStore store) async {}
  Future<void> showTimer(LibraryStore store) async {}
  Future<void> hideTimer() async {}
}

''')
        for i in ("import 'package:flutter_local_notifications/flutter_local_notifications.dart';\n", "import 'package:flutter_timezone/flutter_timezone.dart';\n",
                  "import 'package:timezone/data/latest_all.dart' as tzdata;\n", "import 'package:timezone/timezone.dart' as tz;\n"):
            f.troca(i, '')
    with A('lib/services/lock.dart') as f:
        f.troca('AppLifecycleState.paused', 'AppLifecycleState.hidden')
        f.troca("import 'package:local_auth/local_auth.dart';\n", '')
        f.troca('  final LocalAuthentication _auth = LocalAuthentication();\n', '')
        f.corta('  Future<bool> biometricAvailable()', '  Future<void> setBiometric', '  Future<bool> biometricAvailable() async => false;\n  Future<bool> biometricAuth() async => false;\n\n')
    with A('lib/features/diagnostics/diagnostic_log.dart') as f:
        f.troca("import 'package:device_info_plus/device_info_plus.dart';\n", "import 'package:web/web.dart' as web;\n")
        f.corta('    try {\n      final a = await DeviceInfoPlugin()', '  /// Grava `diagnostics', "    return {'browser': web.window.navigator.userAgent};\n  }\n\n")

    # Fontes que o navegador não consegue consultar de outro site.
    with A('lib/services/book_sources.dart') as f:
        f.troca('        K10plusProvider(client),\n', '')
    with A('packages/book_lookup/lib/src/book_search.dart') as f:
        f.troca('      if (fallbacks && found.where(ranking.isAsked).length < _few) {\n        await ask(K10plusProvider.providerId, () => _k10plus(q.text), loose: true);\n      }\n', '')

    with A('lib/data/cover_store.dart') as f:
        f.troca("import 'package:path/path.dart' as p;\n", "import 'package:path/path.dart' as p;\n\nimport '../services/app_http.dart';\n")
        f.troca('await _client.get(safe).timeout(fetchTimeout)', 'await AppHttpClient.image(_client, safe).timeout(fetchTimeout)')

    # ── leitor ─────────────────────────────────────────────────────────────
    with A('lib/features/add_book/book_search_page.dart') as f:
        # A miniatura é baixada pela tela, sem passar pelo AppHttpClient.
        f.troca("import 'add_book_sheet.dart';\n", "import 'add_book_sheet.dart';\nimport '../../services/app_http.dart';\n")
        f.troca('NetworkImage(_urls[_at])', "NetworkImage('${AppHttpClient.route(Uri.parse(_urls[_at]))}')")
    with A('lib/features/scanner/isbn_scanner.dart') as f:
        f.troca("import 'package:app_settings/app_settings.dart';\n", '')
        f.troca("import '../../services/device.dart';\n", "import '../../services/device.dart';\nimport '../../web/page.dart';\n")
        f.troca('    if (_busy || !_controller.value.isRunning) return;\n    final now = DateTime.now();\n',
                '    if (_busy || !_controller.value.isRunning) return;\n    if (WebPage.cameraStuck) return unawaited(_revive());\n    final now = DateTime.now();\n')
        f.troca('  void _flash(String text,', '''  /// Ao voltar de outro app, o iPhone às vezes congela a câmera: abre de novo. Se
  /// não adiantar, a foto usa a câmera do sistema, que sempre funciona.
  int _revived = 0;
  Future<void> _revive() async {
    _log.add('camera_stuck', {'times': ++_revived});
    await _controller.stop();
    await _start();
    if (_revived > 1 && mounted) _flash('A câmera travou. Toque em Fotografar para ler o código por uma foto.', d: const Duration(seconds: 8));
  }

  void _flash(String text,''')
        f.troca("label: const Text('Número impresso')", "label: const Text('Fotografar')")
        f.troca('Icons.document_scanner_outlined', 'Icons.photo_camera_outlined')
        f.troca("""const _isbnHint = 'Não consegui ler. Ligue a lanterna, afaste e aproxime o livro. '
    'Sem código de barras? Digite ou fotografe o número.';""", """const _isbnHint = 'Não consegui ler. Procure mais luz, afaste e aproxime o livro, '
    'ou toque em Fotografar.';""")
        # Lanterna e zoom não são oferecidos a um app da web.
        f.corta('                // Ligado ao zoom real', '                const SizedBox(height: 6),\n                if (widget.tray')
        f.corta('            ValueListenableBuilder<MobileScannerState>(\n              valueListenable: controller,', '          ]),\n        ),\n      );\n}\n\nconst _isbnHint', '            const SizedBox(width: 48),\n')
        f.corta("        ? 'Para ler o código de barras do livro, permita", '        : unsupported', """        ? 'Feche o Biblio, abra de novo e toque em Permitir quando o iPhone perguntar. '
            'Se ele não perguntar, procure Safari e depois Câmera nos Ajustes. Você também pode fotografar o código ou digitar o ISBN.'
""")
        f.corta('            if (denied)\n              FilledButton(', '            if (!unsupported)')
    with A('lib/features/scanner/printed_isbn.dart') as f:
        f.troca("import '../../services/device.dart';\n", "import '../../services/device.dart';\nimport '../../web/page.dart';\n")
        f.troca('    final text = await read(f.path);\n', '''    // Primeiro as barras; só sem elas procura o número escrito, que demora mais.
    final bars = findPrintedIsbns((await WebPage.barcodes(f.path).catchError((Object _) => <String>[])).join('\\n'));
    final text = bars.isEmpty ? await read(f.path) : null;
''')
        f.troca('    if (found.length == 1) return found.single;\n', '''    if (bars.length == 1) return bars.single;
    if (bars.length > 1) return _choose(context, bars, PhotoText.arranged(Size.zero, const []));
    if (found.length == 1) return found.single;
''')
        f.troca("'Enquadre a linha em que está escrito ISBN.", "'Enquadre o código de barras, ou a linha em que está escrito ISBN.")

    # ── sair do app: o compartilhar do iPhone também guarda ────────────────
    with A('lib/core/poster.dart') as f:
        f.corta('/// Guarda o quadro na galeria', '/// Compartilha as imagens')
        f.corta('Future<void> saveImages(', '/// As cores de fundo oferecidas')
        f.corta('    final dir = await getTemporaryDirectory();', '  } catch (_) {', '''    await LockGate.whileExternal(() => WebPage.share(files: {for (final e in images.entries) '${e.key}.png': Uint8List.fromList(e.value)}, text: text));
''')
        for i in ("import '../web/io.dart';\n", "import 'package:path/path.dart' as p;\n", "import '../web/path_provider.dart';\n", "import 'package:share_plus/share_plus.dart';\n", "import '../services/device.dart';\n"):
            f.troca(i, '')
        f.troca("import 'widgets.dart';\n", "import '../web/page.dart';\nimport 'widgets.dart';\n")
        f.troca("import 'dart:ui' as ui;\n", "import 'dart:typed_data';\nimport 'dart:ui' as ui;\n")
    with A('lib/features/add_book/add_book_sheet.dart') as f:
        f.troca('escolher da galeria', 'escolher das Fotos')
    with A('lib/features/books/cover_picker.dart') as f:
        f.troca("'Escolher da galeria'", "'Escolher das Fotos'")
    with A('lib/services/list_pdf.dart') as f:
        f.troca('f.readAsBytesSync()', 'await f.readAsBytes()')
    with A('lib/core/pdf_book.dart') as f:
        f.troca("import 'dart:io' show ZLibCodec;\n", '')
        f.troca("import 'dart:typed_data';\n", "import 'dart:typed_data';\n\nimport 'package:archive/archive.dart' show ZLibEncoder;\n")
        f.troca('final zip = ZLibCodec();', 'const zip = ZLibEncoder();')
    with A('lib/core/photo.dart') as f:
        f.troca("'a galeria'", "'as Fotos'")
        f.troca('Libere nas configurações do Android.', 'Feche o Biblio, abra de novo e toque em Permitir.')
    with A('lib/features/settings/report_sheet.dart') as f:
        f.corta('  String? said;\n', 'Future<File> reportFile', '''  try {
    await shareFile(await make(), subject: subject);
  } on Object {
    if (context.mounted) toast(context, 'Não deu para gerar o arquivo. Veja se há espaço livre no aparelho.');
  }
}

''')
        f.troca('{required bool save, String? subject}', '{String? subject}')
        f.troca("title: const Text('Enviar')", "title: const Text('Enviar ou guardar')")
        f.corta("        ListTile(leading: const Icon(Icons.download)", '        const SizedBox(height: 8)')
        f.troca('save: save, ', '')
    with A('lib/features/settings/export_page.dart') as f:
        f.troca('_run(BuildContext context, {required bool save})', '_run(BuildContext context)')
        f.troca('save: save, ', '')
        f.troca('_run(context, save: false)', '_run(context)')
        f.troca("child: const Text('Enviar')", "child: const Text('Enviar ou guardar')")
        f.corta('              TextButton(\n                onPressed: () => _run(context, save: true)', '            ]),')
    with A('lib/features/notes/quote_card_page.dart') as f:
        f.corta("                IconButton(tooltip: 'Guardar na galeria'", '                FilledButton.icon(')
        f.corta('  Future<void> _save() async {', '  @override\n  Widget build')
        f.troca('  bool _cut = false, _busy = false, _aside = true;\n', '  bool _cut = false, _aside = true;\n')
        f.troca("label: const Text('Enviar')", "label: const Text('Enviar ou guardar')")
    with A('lib/features/books/reading_card_page.dart') as f:
        f.corta("                IconButton(tooltip: 'Guardar na galeria'", '                FilledButton.icon(')
        f.troca("label: const Text('Compartilhar')", "label: const Text('Enviar ou guardar')")
    with A('lib/features/organize/collection_page.dart') as f:
        f.troca("title: const Text('Enviar em PDF')", "title: const Text('Enviar ou guardar em PDF')")
        f.corta("        ListTile(leading: const Icon(Icons.download), title: const Text('Guardar o PDF em Downloads')", "        ListTile(leading: const Icon(Icons.notes)")
        f.troca("save: how == 'save', ", '')
    with A('lib/features/books/calendar_share_page.dart') as f:
        f.corta('              TextButton.icon(\n                onPressed: () => savePoster', '              FilledButton.icon(')
        f.troca("label: const Text('Enviar')", "label: const Text('Enviar ou guardar')")
    with A('lib/features/shelves/labels_page.dart') as f:
        for i in ("import 'package:path/path.dart' as p;\n", "import '../../services/device.dart';\n", "import '../../services/lock.dart';\n"):
            f.troca(i, '')
        f.troca("label: const Text('Enviar PDF')", "label: const Text('Enviar, guardar ou imprimir')")
        f.corta('            FilledButton.icon(\n              onPressed: n == 0 || _busy', '          ]),\n        ),\n      ),\n      body')
    with A('lib/features/settings/backup_page.dart') as f:
        f.corta('  /// Até o Android 9 é preciso', '  Future<void> _send(')
        f.corta('                  : auto.inDownloads\n', '              style: muted,', "                  : 'Está dentro do Biblio. Se o ícone for apagado da Tela de Início, ela vai junto.',\n")
        f.corta('            if (last != null && !auto.inDownloads)', '            const SizedBox(height: 14),\n            FilledButton.icon(')
        f.troca("title('Guarde uma fora do aparelho')", "title('Guarde uma fora do iPhone')")
        f.troca("'Se o celular se perder, as cópias que estão nele vão junto. Mande uma para o Drive ou para o seu e-mail. '",
                "'Se o ícone do Biblio for apagado, ou o iPhone se perder, as cópias daqui vão junto. Guarde uma no iCloud Drive ou mande para o seu e-mail. '")
        f.troca("label: const Text('Enviar uma cópia')", "label: const Text('Enviar ou guardar uma cópia')")
        f.troca("sai da pasta do app.'", "sai deste aparelho.'")
        for i in ("import '../../services/device.dart';\n", "import '../../services/lock.dart';\n"):
            f.troca(i, '')
    with A('lib/features/home/home_page.dart') as f:
        f.troca('    final cards = <Widget>[\n', '    final cards = <Widget>[\n      if (KeepSafeCard.due(store, now)) KeepSafeCard(now: now),\n')
        f.texto = re.sub(r"(?m)^(import '\.\./\.\./core/theme\.dart';)$", r"\1\nimport '../../web/keep_safe_card.dart';", f.texto, count=1)

    # ── ajustes que aqui não teriam efeito ─────────────────────────────────
    with A('lib/features/settings/settings_page.dart') as f:
        f.corta("          tile(Icons.notifications_outlined, 'Notificações'", "          tile(Icons.lock_outline")
        f.troca("'Senha e biometria'", "'Senha para abrir o Biblio'")
        f.corta('class NotificationSettings extends', 'class LockSettings extends')
        f.corta("        SwitchListTile(\n          title: const Text('Usar biometria')", '      ],\n      const Padding(')
        f.corta('  bool? _bioAvailable;\n', '  @override\n  Widget build(BuildContext context) {\n    final store = context.watch<LibraryStore>();\n    final lock')
        f.troca('nesse caso, reinstale o app e volte a uma cópia de segurança.', 'nesse caso, apague o Biblio da Tela de Início, instale de novo e volte a uma cópia guardada fora dele.')
        f.corta("      SwitchListTile(\n        title: const Text('Vibrar ao ler um código')", "      SwitchListTile(\n        title: const Text('Bipe ao ler um código')")
        f.troca("import '../../services/notifications.dart';\n", '')
        f.troca("import '../notes/review_settings.dart';\n", '')
    with A('lib/features/notes/review_settings.dart') as f:
        f.corta('    final m = store.reviewReminderMinutes;', '    return Scaffold(')
        f.corta("            SwitchListTile(\n              title: const Text('Avisar quando houver revisão')", '          ]),\n        ),\n      ]),\n    );')
        f.troca("import '../../services/notifications.dart';\n", '')
    with A('lib/features/recovery/recovery_page.dart') as f:
        f.troca('Não desinstale o app nem limpe os dados dele: isso, sim, os apagaria.', 'Não apague o Biblio da Tela de Início nem limpe os dados do Safari: isso, sim, os apagaria.')
    with A('lib/features/rewind/rewind_page.dart') as f:
        f.troca("title: const Text('Compartilhar esta ficha')", "title: const Text('Enviar ou guardar esta ficha')")
        f.troca("title: Text('Compartilhar os $n quadros')", "title: Text('Enviar ou guardar os $n quadros')")
        f.corta('        ListTile(leading: const Icon(Icons.download_rounded)', '        const SizedBox(height: 8)')
        f.corta('                else\n                  Flexible(\n                    flex: 4,', '              ]),\n            ),\n')
        f.troca('await (all.save ? saveImages(context, make) : shareImages(context, make, text: text));', 'await shareImages(context, make, text: text);')

    # O compilador da web aceita estas bibliotecas e só falha quando o trecho roda.
    for f in lib.rglob('*.dart'):
        if re.search(r"(?m)^\s*(import|export) .*dart:(io|isolate|ffi)", f.read_text()):
            faltas.append(f'{f.relative_to(destino)}: ainda usa uma biblioteca que não existe no navegador')


def baixar(url, para):
    para.parent.mkdir(parents=True, exist_ok=True)
    if not para.exists():
        with urllib.request.urlopen(url, timeout=120) as r:
            para.write_bytes(r.read())
    return para


def externos(destino, guarda):
    """O banco de dados, o leitor de códigos e o de texto, servidos pelo próprio site."""
    import tarfile
    marcas = json.loads((AQUI / 'externos.json').read_text()) if (AQUI / 'externos.json').exists() else {}
    novas = {}

    def confere(f):
        novas[f.name] = hashlib.sha256(f.read_bytes()).hexdigest()
        if marcas.get(f.name, novas[f.name]) != novas[f.name]:
            sys.exit(f'{f.name} não é o arquivo de sempre. Nada foi montado.')
        return f

    travado = re.search(r'\n  sqlite3:\n(?:    .*\n)*?    version: "([^"]+)"', (destino / 'pubspec.lock').read_text())
    if travado and travado[1] != SQLITE:
        sys.exit(f'O pacote sqlite3 agora é {travado[1]}: atualize SQLITE em montar.py e refaça externos.json.')
    w = confere(baixar(f'https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-{SQLITE}/sqlite3.wasm', guarda / f'sqlite3-{SQLITE}.wasm'))
    shutil.copy(w, destino / 'web/sqlite3.wasm')
    for pacote, (versao, arquivos) in NPM.items():
        curto = pacote.split('/')[-1]
        tgz = confere(baixar(f'https://registry.npmjs.org/{pacote}/-/{curto}-{versao}.tgz', guarda / f'{pacote.replace("/", "_")}-{versao}.tgz'))
        with tarfile.open(tgz) as t:
            for de, para in arquivos.items():
                alvo = destino / 'web/leitor' / para
                alvo.parent.mkdir(parents=True, exist_ok=True)
                alvo.write_bytes(t.extractfile(f'package/{de}').read())
    (AQUI / 'externos.json').write_text(json.dumps(novas, indent=2, sort_keys=True) + '\n')


def flutter():
    exe = shutil.which('flutter')
    if not exe:
        sys.exit('O Flutter precisa estar no PATH.')
    return pathlib.Path(exe)


def letras(destino):
    pasta = flutter().resolve().parent / 'cache/artifacts/material_fonts'
    for n in ('Regular', 'Italic', 'Medium', 'Bold', 'Black'):
        shutil.copy(pasta / f'Roboto-{n}.ttf', destino / 'assets/fonts')


# Muda quando só a parte do iPhone muda; volta a 1 com uma versão nova do app.
REVISAO = 1


def fechar(site, versao):
    """Tira o que não se usa e escreve a lista do que fica guardado no aparelho."""
    for nome in ('flutter_service_worker.js', '.last_build_id'):
        (site / nome).unlink(missing_ok=True)
    for f in [*site.rglob('*.symbols'), *site.rglob('*.map')]:
        f.unlink()
    for nome in ('skwasm.js', 'skwasm.wasm', 'skwasm_heavy.js', 'skwasm_heavy.wasm', 'skwasm_st.js', 'skwasm_st.wasm', 'wimp.js', 'wimp.wasm'):
        (site / 'canvaskit' / nome).unlink(missing_ok=True)
    shutil.rmtree(site / 'canvaskit/experimental_webparagraph', ignore_errors=True)
    # Vale em qualquer endereço: na raiz (biblio.netlify.app/) ou numa pasta (alguem.github.io/Biblioteca/).
    pagina = site / 'index.html'
    if '<base href="/">' not in pagina.read_text():
        sys.exit('index.html saiu sem o endereço de base esperado.')
    pagina.write_text(pagina.read_text().replace('<base href="/">', '<base href="./">'))
    # O GitHub Pages trata nomes com _ de outro jeito sem este arquivo.
    (site / '.nojekyll').write_text('')
    js = site / 'biblio.js'
    js.write_text(js.read_text().replace('{{VERSAO}}', versao))
    fora = re.compile(r'^(sw\.js|\.nojekyll|_headers|_redirects|index\.html|canvaskit/chromium/.*|leitor/(tesseract|nucleo|idiomas).*|.*LICENSE.*)$')
    todos = sorted(f.relative_to(site).as_posix() for f in site.rglob('*') if f.is_file())
    marca = hashlib.sha256()
    for n in todos:
        if n != 'sw.js':
            marca.update(n.encode() + (site / n).read_bytes())
    sw = site / 'sw.js'
    sw.write_text(sw.read_text().replace('{{VERSAO}}', marca.hexdigest()[:12]).replace('{{LISTA}}', json.dumps(['./', *(n for n in todos if not fora.match(n))])))


def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument('--destino', type=pathlib.Path, default=RAIZ / 'build/iphone', help='onde montar (padrão: build/iphone, fora do git)')
    a.add_argument('--so-codigo', action='store_true', help='prepara a cópia sem compilar')
    o = a.parse_args()
    destino = o.destino.resolve()
    if destino == RAIZ or destino in RAIZ.parents or any(destino == RAIZ / n or (RAIZ / n) in destino.parents for n in ('lib', 'android', 'assets', 'packages', 'test', 'iphone')):
        sys.exit('O destino precisa ser uma pasta à parte.')
    copiar(destino)
    trocar(destino)
    if faltas:
        sys.exit('O app Android mudou em pontos que esta receita ajusta. Reveja em iphone/montar.py:\n  ' + '\n  '.join(faltas))
    externos(destino, destino.parent / 'iphone-externos')
    letras(destino)
    versao = re.search(r'(?m)^version: ([\d.]+)', (RAIZ / 'pubspec.yaml').read_text())[1] + (f'-{REVISAO}' if REVISAO > 1 else '')
    subprocess.run([flutter(), 'pub', 'get'], cwd=destino, check=True, stdout=subprocess.DEVNULL)
    if o.so_codigo:
        return
    subprocess.run([flutter(), 'build', 'web', '--no-pub', '--release', '--no-web-resources-cdn', '--no-wasm-dry-run', f'--dart-define=VERSAO={versao}'], cwd=destino, check=True)
    site = destino / 'build/web'
    fechar(site, versao)
    zip_ = shutil.make_archive(str(destino.parent / f'Biblio-iPhone-{versao}'), 'zip', site)
    print(f'Pronto: {zip_} ({pathlib.Path(zip_).stat().st_size / 1e6:.1f} MB)')


if __name__ == '__main__':
    main()
