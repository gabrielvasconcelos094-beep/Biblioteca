import 'dart:io';

import 'package:path/path.dart' as p;

import 'auto_backup.dart';

/// O que dá para fazer quando o banco de dados não abre. Nada daqui apaga dados: o
/// arquivo com defeito é guardado com outro nome, e continua no aparelho.
class Recovery {
  /// A pasta de documentos do app.
  final Directory root;
  const Recovery(this.root);

  static const _name = 'biblioteca.sqlite';
  File get database => File(p.join(root.path, _name));
  Directory get backups => Directory(p.join(root.path, 'backups'));

  /// As cópias que há no aparelho, da mais nova para a mais antiga.
  List<SavedBackup> copies() => !backups.existsSync()
      ? const []
      : ([for (final f in backups.listSync()) if (f is File) ?SavedBackup.of(f)]..sort((a, b) => b.at.compareTo(a.at)));

  /// Tira do caminho o banco que não abre, com os arquivos que o acompanham, para o
  /// app começar um novo. Devolve onde ele ficou guardado.
  File setAside({DateTime? now}) {
    final t = (now ?? DateTime.now()).toIso8601String().substring(0, 19).replaceAll(':', '-');
    final to = p.join(root.path, 'biblioteca-guardada-$t.sqlite');
    for (final tail in const ['-wal', '-shm', '-journal', '']) {
      final f = File('${database.path}$tail');
      if (f.existsSync()) f.renameSync('$to$tail');
    }
    return File(to);
  }
}
