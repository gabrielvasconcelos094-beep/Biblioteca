import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;

import '../data/library_store.dart';
import '../domain/days.dart';
import 'backup.dart';
import 'device.dart';

/// Por que se guardou uma cópia fora da rotina.
enum BackupReason {
  restore('antes-de-restaurar', 'Antes de restaurar'),
  import('antes-de-importar', 'Antes de importar'),
  delete('antes-de-excluir', 'Antes de excluir vários livros'),
  review('antes-de-rever', 'Antes de rever com uma IA'),
  names('antes-de-mudar-nomes', 'Antes de mudar nomes');

  final String prefix, label;
  const BackupReason(this.prefix, this.label);
}

/// Uma cópia guardada neste aparelho.
class SavedBackup {
  final File file;
  final DateTime at;
  final int books;
  final int bytes;

  /// Feita logo antes de algo grande, para poder voltar atrás; nula = a de rotina.
  final BackupReason? before;
  const SavedBackup(this.file, this.at, this.books, this.bytes, {this.before});

  static final _name =
      RegExp('^(${['biblioteca', for (final r in BackupReason.values) r.prefix].join('|')})' r'-(\d{4})-(\d\d)-(\d\d)-(\d\d)h(\d\d)-(\d+)-livros?\.zip$');

  static String nameFor(DateTime t, int books, {BackupReason? before}) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${before?.prefix ?? 'biblioteca'}-${t.year}-${two(t.month)}-${two(t.day)}-'
        '${two(t.hour)}h${two(t.minute)}-$books-${books == 1 ? 'livro' : 'livros'}.zip';
  }

  static SavedBackup? of(File f) {
    final m = _name.firstMatch(p.basename(f.path));
    if (m == null) return null;
    int n(int i) => int.parse(m[i]!);
    return SavedBackup(f, DateTime(n(2), n(3), n(4), n(5), n(6)), n(7), f.lengthSync(),
        before: BackupReason.values.where((r) => r.prefix == m[1]).firstOrNull);
  }
}

/// Cópias automáticas: uma por dia em que algo mudou. Ficam as três últimas, mais
/// uma de cada uma das duas semanas e dos dois meses anteriores: o engano que só se
/// percebe depois de dias ainda tem volta. São guardadas na pasta do app e também em Downloads/Biblioteca, que
/// sobrevive à desinstalação (até o Android 9, depois que a pessoa permite).
class AutoBackup extends ChangeNotifier with WidgetsBindingObserver {
  final LibraryStore store;
  final BackupService service;
  final Directory root;
  AutoBackup(this.store, this.service, this.root);

  static const keep = 3, weeks = 2, months = 2;

  Directory get dir => Directory(p.join(root.path, 'backups'));

  bool get enabled => store.setting('auto_backup') != '0';
  Future<void> setEnabled(bool on) => store.putSetting('auto_backup', on ? '1' : '0');

  DateTime? _date(String key) => DateTime.tryParse(store.setting(key) ?? '');
  DateTime? get last => _date('auto_backup_last');

  /// A última cópia também foi para Downloads/Biblioteca.
  bool get inDownloads => store.setting('auto_backup_downloads') == '1';

  /// Última vez que uma cópia foi enviada para fora do aparelho.
  DateTime? get lastSent => _date('backup_sent_last');
  Future<void> markSent([DateTime? now]) => store.putSetting('backup_sent_last', (now ?? DateTime.now()).toIso8601String());

  Future<SavedBackup?>? _running;
  bool get running => _running != null;

  void start() {
    WidgetsBinding.instance.addObserver(this);
    // Deixa a abertura do app terminar antes.
    Timer(const Duration(seconds: 6), () => unawaited(runIfDue()));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) unawaited(runIfDue());
  }

  /// Faz a cópia do dia, se está ligada e algo mudou desde a última.
  Future<SavedBackup?> runIfDue({DateTime? now}) async {
    final t = now ?? DateTime.now();
    final l = last;
    if (!enabled || !store.loaded || store.snap.books.isEmpty) return null;
    // No mesmo dia, no máximo de três em três horas: a nova substitui a anterior.
    if (l != null && dayOf(l) == dayOf(t) && t.difference(l) < const Duration(hours: 3)) return null;
    try {
      if (await service.fingerprint() == store.setting('auto_backup_print')) return null;
      return await save(now: t);
    } on Object catch (e) {
      debugPrint('cópia automática: $e'); // tenta de novo na próxima vez
      return null;
    }
  }

  /// Faz uma cópia agora. Biblioteca vazia não gera cópia: não pode tomar o
  /// lugar de uma que tem livros.
  Future<SavedBackup?> save({DateTime? now, BackupReason? before}) async {
    while (_running != null) {
      await _running!.then((_) {}, onError: (_) {});
    }
    final job = _save(now ?? DateTime.now(), before);
    _running = job;
    notifyListeners();
    try {
      return await job;
    } finally {
      _running = null;
      notifyListeners();
    }
  }

  Future<SavedBackup?> _save(DateTime t, BackupReason? before) async {
    final n = store.snap.books.length;
    if (n == 0) return null;
    final print = await service.fingerprint();
    final name = SavedBackup.nameFor(t, n, before: before);
    final file = await service.exportToFile(dir, name: name, now: t);
    await _sweepPartial(t);
    final others = [for (final b in await list()) if (b.file.path != file.path && (b.before == null) == (before == null)) b];
    if (before != null) {
      await _delete(others.skip(keep - 1).toList());
    } else {
      await _delete(expired(others, t, n));
      final copied = await Device.copyToDownloads(file.path, name);
      if (copied) {
        await Device.pruneDownloads(name.substring(0, 'biblioteca-0000-00-00'.length), 1);
        await Device.pruneDownloads('biblioteca-', keep);
      }
      await store.putSetting('auto_backup_print', print);
      await store.putSetting('auto_backup_last', t.toIso8601String());
      await store.putSetting('auto_backup_downloads', copied ? '1' : '0');
      await store.reload();
    }
    return SavedBackup.of(file);
  }

  /// Restos de cópias que o sistema interrompeu no meio. As de hoje ficam: podem
  /// estar sendo escritas agora.
  Future<void> _sweepPartial(DateTime t) async {
    if (!await dir.exists()) return;
    await for (final f in dir.list()) {
      if (f is! File || !f.path.endsWith('.zip.parcial')) continue;
      try {
        if (t.difference(await f.lastModified()) > const Duration(days: 1)) await f.delete();
      } on FileSystemException {
        continue;
      }
    }
  }

  /// Das cópias [others] (da mais nova para a mais antiga), as que já podem sair
  /// depois da que se fez em [t] com [books] livros.
  static List<SavedBackup> expired(List<SavedBackup> others, DateTime t, int books) {
    final days = {dayOf(t)}, byWeek = <int>{}, byMonth = <int>{};
    final out = <SavedBackup>[];
    for (final b in others) {
      final day = dayOf(b.at);
      if (days.contains(day)) {
        out.add(b); // do mesmo dia, só a última
        continue;
      }
      if (days.length < keep) {
        days.add(day);
        continue;
      }
      final week = daysBetween(DateTime(2001), day) ~/ 7, month = day.year * 12 + day.month;
      final first = !byWeek.contains(week) && byWeek.length < weeks, firstOfMonth = !byMonth.contains(month) && byMonth.length < months;
      if (first) byWeek.add(week);
      if (firstOfMonth) byMonth.add(month);
      if (!first && !firstOfMonth) out.add(b);
    }
    // Se a biblioteca encolheu, a mais nova das cópias com mais livros fica: pode ser
    // a única que tem o que se perdeu.
    final most = others.fold<int>(0, (a, b) => b.books > a ? b.books : a);
    if (most > books) out.remove(others.firstWhere((b) => b.books == most));
    return out;
  }

  /// Antes de algo que troca ou apaga muita coisa, guarda a biblioteca como está. Se
  /// não der (sem espaço, por exemplo), lança: sem a cópia, a ação não deve seguir.
  Future<void> protect(BackupReason why) => save(before: why);

  /// As cópias na pasta do app, da mais nova para a mais antiga.
  Future<List<SavedBackup>> list() async {
    if (!await dir.exists()) return const [];
    return [
      await for (final f in dir.list()) if (f is File) ?SavedBackup.of(f),
    ]..sort((a, b) => b.at.compareTo(a.at));
  }

  Future<void> _delete(Iterable<SavedBackup> l) async {
    for (final b in l) {
      if (await b.file.exists()) await b.file.delete();
    }
  }

  Future<void> delete(SavedBackup b) async {
    await _delete([b]);
    notifyListeners();
  }

  /// Substitui tudo pelo conteúdo de [c], guardando antes uma cópia do que há.
  Future<void> restore(BackupContent c) async {
    await protect(BackupReason.restore);
    await service.restore(c);
    await store.reload();
    notifyListeners();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
