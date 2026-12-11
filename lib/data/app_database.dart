import 'package:drift/drift.dart';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

/// Estado dos metadados de um livro.
/// complete/partial: vindos de provedores · pending: só o ISBN (sem rede) ·
/// manual: digitado pelo usuário.
enum MetadataStatus { complete, partial, pending, manual }

@DataClassName('BookRow')
class Books extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// ISBN-13 canônico; NULL para livros sem ISBN. A unicidade é um ÍNDICE
  /// PARCIAL (criado na migração), não uma constraint de coluna: assim pode ser
  /// removida sem reconstruir a tabela (exemplares múltiplos — Consulta 5).
  TextColumn get isbn13 => text().nullable()();
  TextColumn get title => text()();
  TextColumn get subtitle => text().nullable()();

  /// Lista JSON de autores.
  TextColumn get authors => text().withDefault(const Constant('[]'))();
  TextColumn get publisher => text().nullable()();
  IntColumn get publishedYear => integer().nullable()();
  IntColumn get pageCount => integer().nullable()();

  /// ISO 639-1 do idioma da EDIÇÃO lida (base das estatísticas por idioma).
  TextColumn get languageCode => text().nullable()();
  TextColumn get description => text().nullable()();

  /// Caminho RELATIVO da capa dentro de `covers/` (resolvido em tempo de execução).
  TextColumn get coverFile => text().nullable()();
  TextColumn get metadataStatus => text()();

  /// Campos editados pelo usuário (lista JSON): o preenchimento tardio não os sobrescreve.
  TextColumn get userEditedFields => text().withDefault(const Constant('[]'))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

/// Payload BRUTO por provedor (permite refazer a fusão se as regras mudarem).
@DataClassName('CacheRow')
class MetadataCache extends Table {
  TextColumn get isbn13 => text()();
  TextColumn get providerId => text()();
  TextColumn get payload => text()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {isbn13, providerId};
}

@DataClassName('PendingRow')
class PendingLookups extends Table {
  TextColumn get isbn13 => text()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get nextTryAt => dateTime()();

  @override
  Set<Column> get primaryKey => {isbn13};
}

@DriftDatabase(tables: [Books, MetadataCache, PendingLookups])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? _openOnDevice());

  /// SQLite embarcado (sqlite3_flutter_libs), em isolate de segundo plano:
  /// mesma versão do SQLite em todos os aparelhos, sem depender do SQLite do sistema.
  static QueryExecutor _openOnDevice() => LazyDatabase(() async {
        final dir = await getApplicationDocumentsDirectory();
        return NativeDatabase.createInBackground(
          File(p.join(dir.path, 'biblioteca.sqlite')),
        );
      });

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await customStatement(
            'CREATE UNIQUE INDEX idx_books_isbn13 ON books(isbn13) '
            'WHERE isbn13 IS NOT NULL',
          );
        },
      );
}
