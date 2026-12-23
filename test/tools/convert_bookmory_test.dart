// Ferramenta (não é teste de unidade): converte um backup do Bookmory num
// backup da Biblioteca (.json), para "Restaurar backup" no app. Só roda quando
// BOOKMORY_ZIP e BOOKMORY_OUT estão definidos. BOOKMORY_COVERS (opcional) é
// uma pasta com capas já baixadas e um `index.json` {url: arquivo}.
//   BOOKMORY_ZIP=… BOOKMORY_OUT=… flutter test test/tools/convert_bookmory_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:biblioteca/data/app_database.dart';
import 'package:biblioteca/data/book_repository.dart';
import 'package:biblioteca/data/cover_store.dart';
import 'package:biblioteca/services/backup.dart';
import 'package:biblioteca/data/library_store.dart';
import 'package:biblioteca/services/import/importer.dart';
import 'package:biblioteca/services/import/incoming.dart';
import 'package:biblioteca/services/import/open_file.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

void main() {
  final env = Platform.environment;
  test('converter', skip: env['BOOKMORY_ZIP'] == null || env['BOOKMORY_OUT'] == null, () async {
    final tmp = Directory.systemTemp.createTempSync('bkm_conv');
    final db = AppDatabase(NativeDatabase.memory());
    final covers = CoverStore(tmp, http.Client());
    final store = LibraryStore(db);
    await store.start();
    final lib = await openLibraryFile(File(env['BOOKMORY_ZIP']!).readAsBytesSync(), tmp) as IncomingLibrary;
    final rep = await LibraryImporter(store, covers).run(lib);
    // ignore: avoid_print
    print('livros ${rep.added.length}, leituras ${rep.reads}, notas ${rep.notes}, capas do arquivo ${rep.covers}, '
        'capas por endereço ${rep.coverUrls.length}, a consultar ${rep.toLookUp}\n${lib.remarks.join('\n')}');
    final cdir = env['BOOKMORY_COVERS'];
    if (cdir != null && File('$cdir/index.json').existsSync()) {
      final index = jsonDecode(File('$cdir/index.json').readAsStringSync()) as Map<String, dynamic>;
      for (final e in rep.coverUrls.entries) {
        final f = File('$cdir/${index[e.value] ?? index[e.value.replaceFirst('https://', 'http://')]}');
        final c = f.existsSync() ? CoverStore.inspect(f.readAsBytesSync()) : null;
        if (c != null) await BookRepository(db).setCover(e.key, await covers.save(e.key, c));
      }
    }
    final out = File(env['BOOKMORY_OUT']!);
    await (await BackupService(db, covers).exportToFile(tmp)).copy(out.path);
    // Conferência: restaura num banco novo, como o app faz, e compara.
    final db2 = AppDatabase(NativeDatabase.memory());
    final tmp2 = Directory.systemTemp.createTempSync('bkm_restore');
    await BackupService(db2, CoverStore(tmp2, http.Client())).restore(await BackupService.open(out.readAsBytesSync()));
    Future<List<int>> counts(AppDatabase d) async => [
          (await d.select(d.books).get()).length,
          (await d.select(d.reads).get()).length,
          (await d.select(d.readingSessions).get()).length,
          (await d.select(d.notes).get()).length,
          (await d.select(d.tags).get()).length,
          (await d.select(d.bookTags).get()).length,
          (await d.select(d.collectionBooks).get()).length,
          (await d.select(d.books).get()).where((b) => b.coverFile != null).length,
        ];
    final a = await counts(db), b = await counts(db2);
    expect(b, a);
    final covered = (await db2.select(db2.books).get()).where((x) => x.coverFile != null);
    for (final x in covered) {
      expect(CoverStore(tmp2, http.Client()).resolve(x.coverFile!).existsSync(), isTrue);
    }
    // ignore: avoid_print
    print('RESTAURACAO OK: livros, leituras, sessões, notas, tags, livro-tag, coleção-livro, capas = $b');
    store.dispose();
    await db2.close();
    tmp2.deleteSync(recursive: true);
    await db.close();
    tmp.deleteSync(recursive: true);
  });
}
