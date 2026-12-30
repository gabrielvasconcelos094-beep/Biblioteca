import 'package:drift/drift.dart';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' show Database;

import '../domain/collections.dart';
import 'vocabulary_seed.dart';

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

  // ---- v2 ----
  /// A última nota dada, de 0 a 5 (passos de 0,5); NULL = sem avaliação. A de cada
  /// leitura fica em [Reads.rating]; esta é sempre a da mais recente que tem nota.
  RealColumn get rating => real().nullable()();
  TextColumn get seriesName => text().nullable()();
  RealColumn get seriesIndex => real().nullable()();

  /// "Quero ler": só a vontade. Desde a v9 não diz nada sobre a posse, que está em
  /// [acquisition] e em [digital] (veja `domain/possession.dart`).
  BoolColumn get wishlist => boolean().withDefault(const Constant(false))();

  /// O exemplar IMPRESSO: owned | purchased | rented | borrowed | none (não tenho).
  /// [price], [acquiredAt] e [dueAt] são dele.
  TextColumn get acquisition => text().withDefault(const Constant('owned'))();
  RealColumn get price => real().nullable()();
  DateTimeColumn get acquiredAt => dateTime().nullable()();

  /// Devolução (aluguel/empréstimo).
  DateTimeColumn get dueAt => dateTime().nullable()();

  // ---- v4 ----
  /// print | ebook | audio (NULL = não informado).
  TextColumn get format => text().nullable()();

  /// Idioma ORIGINAL da obra (ISO 639-1): separa "li no original" de "li a
  /// tradução". [languageCode] continua sendo o idioma da edição lida.
  TextColumn get originalLanguage => text().nullable()();

  /// Lista JSON de tradutores.
  TextColumn get translators => text().withDefault(const Constant('[]'))();

  /// Cor dominante da capa (ARGB), calculada uma vez: lombada na estante visual.
  IntColumn get coverColor => integer().nullable()();

  // ---- v5: sobre a obra, sempre preenchido à mão ----
  /// País onde o livro foi escrito (ISO 3166-1, duas letras).
  TextColumn get originCountry => text().nullable()();

  /// Ano em que a obra foi escrita; negativo = antes de Cristo.
  /// [publishedYear] continua sendo o ano da edição.
  IntColumn get originalYear => integer().nullable()();

  // ---- v9 ----
  /// O exemplar DIGITAL, à parte do impresso: um livro pode estar nos dois acervos.
  /// kindle | other (outro formato digital); nulo = não tenho.
  TextColumn get digital => text().nullable()();

  /// O digital foi comprado? Nulo = não se disse.
  BoolColumn get digitalBought => boolean().nullable()();
  RealColumn get digitalPrice => real().nullable()();
  DateTimeColumn get digitalAt => dateTime().nullable()();

  // ---- v13 ----
  /// A cor da lombada dita pela pessoa (ARGB); nulo = a que o app tirou da capa, em
  /// [coverColor]. Trocar a capa não mexe nela.
  IntColumn get spineColor => integer().nullable()();

  // ---- v16 ----
  /// Quanto a pessoa leva neste livro, dito por ela: segundos por página ou, pelo que
  /// falta no Kindle, o livro inteiro. Só um dos dois tem valor.
  RealColumn get pageSeconds => real().nullable()();
  IntColumn get wholeSeconds => integer().nullable()();

  // ---- v14 ----
  /// Que edição é esta, por extenso: "Bilíngue", "2ª edição", "Caixa 80".
  TextColumn get edition => text().nullable()();
}

/// Uma "leitura" de um livro (permite ler de novo). O status do livro é
/// derivado da leitura mais recente: sem leituras = não iniciado.
@DataClassName('ReadRow')
class Reads extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get bookId => integer().references(Books, #id, onDelete: KeyAction.cascade)();

  /// reading | paused | done | gaveUp
  TextColumn get status => text()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get finishedAt => dateTime().nullable()();
  IntColumn get currentPage => integer().withDefault(const Constant(0))();

  /// v5: de quando terminou só se sabe o ano. [finishedAt] guarda um dia desse
  /// ano para ordenar; ele não vale para mês, dia nem calendário.
  BoolColumn get yearOnly => boolean().withDefault(const Constant(false))();

  /// v10: a pessoa sabe quando começou? Se não, [startedAt] só serve para ordenar
  /// (repete o término ou é `kUnknownDate`). Antes isto se deduzia de as duas datas
  /// serem iguais, e o começo no próprio dia do término se perdia.
  BoolColumn get startKnown => boolean().withDefault(const Constant(true))();

  /// v13: a nota dada a esta leitura. Reler e dar outra não muda a de antes.
  RealColumn get rating => real().nullable()();

  /// v13: em que exemplar foi lido, para quem tem os dois: print | digital | both.
  /// Nulo = não se disse.
  TextColumn get medium => text().nullable()();
}

@DataClassName('SessionRow')
class ReadingSessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get readId => integer().references(Reads, #id, onDelete: KeyAction.cascade)();
  IntColumn get bookId => integer().references(Books, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get startedAt => dateTime()();
  IntColumn get seconds => integer()();
  IntColumn get startPage => integer().withDefault(const Constant(0))();
  IntColumn get endPage => integer().withDefault(const Constant(0))();

  /// v6: até onde leu, em %, se foi assim que a pessoa registrou (Kindle).
  IntColumn get percent => integer().nullable()();

  /// v6: o que a pessoa escreveu no diário ao guardar a sessão.
  TextColumn get comment => text().nullable()();

  /// v9: o Gostômetro neste momento da leitura, de 1 (detestando) a 5 (adorando).
  IntColumn get mood => integer().nullable()();

  /// v13: o trecho do livro que o comentário acompanha.
  TextColumn get quote => text().nullable()();
}

/// Avanço de página registrado fora do cronômetro (ex.: "estou na página 142").
/// Junto com as sessões, diz QUANDO cada página foi lida — base do ritmo diário
/// e do "quanto li hoje" do plano de leitura — e forma o diário de cada livro.
@DataClassName('PageMarkRow')
class PageMarks extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// v6: nulo = a leitura foi apagada, mas o comentário ficou no diário. Não
  /// conta em nenhuma estatística.
  IntColumn get readId => integer().nullable().references(Reads, #id, onDelete: KeyAction.setNull)();
  IntColumn get bookId => integer().references(Books, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get at => dateTime()();
  IntColumn get fromPage => integer()();
  IntColumn get toPage => integer()();

  /// v4: o usuário disse que já tinha lido estas páginas antes (livro começado
  /// antes de entrar no app). Conta no progresso, não em "páginas de hoje".
  BoolColumn get undated => boolean().withDefault(const Constant(false))();

  /// v6: o progresso como a pessoa o registrou, em %. Nulo = em páginas. Cada
  /// registro guarda o seu formato: nunca é convertido depois.
  IntColumn get percent => integer().nullable()();

  /// v6: o que a pessoa escreveu no diário neste momento da leitura.
  TextColumn get comment => text().nullable()();

  /// v9: o Gostômetro, como em [ReadingSessions.mood].
  IntColumn get mood => integer().nullable()();

  /// v13: como em [ReadingSessions.quote].
  TextColumn get quote => text().nullable()();
}

/// Livro emprestado A ALGUÉM (v4): o Localizador avisa que ele não está na
/// prateleira. Empréstimo em aberto = [returnedAt] nulo.
@DataClassName('LoanRow')
class Loans extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get bookId => integer().references(Books, #id, onDelete: KeyAction.cascade)();
  TextColumn get person => text()();
  DateTimeColumn get lentAt => dateTime()();
  DateTimeColumn get dueAt => dateTime().nullable()();
  DateTimeColumn get returnedAt => dateTime().nullable()();
}

@DataClassName('NoteRow')
class Notes extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get bookId => integer().references(Books, #id, onDelete: KeyAction.cascade)();

  /// quote (trecho) | thought (ideia) | memory (lembrança) | summary (resumo) | question (pergunta)
  TextColumn get kind => text().withDefault(const Constant('quote'))();
  TextColumn get body => text()();
  IntColumn get page => integer().nullable()();
  BoolColumn get liked => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  // ---- v4: revisão espaçada ----
  /// Degrau da revisão (0 = nunca revisada).
  IntColumn get reviewLevel => integer().withDefault(const Constant(0))();
  DateTimeColumn get reviewedAt => dateTime().nullable()();
  DateTimeColumn get nextReviewAt => dateTime().nullable()();
}

/// O histórico que veio do Skoob, como estava lá. É uma lembrança, e não parte das
/// leituras: nada do que o app conta (progresso, datas, releituras, Gostômetro) olha
/// para esta tabela.
@DataClassName('SkoobRow')
class SkoobEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get bookId => integer().references(Books, #id, onDelete: KeyAction.cascade)();

  /// O arquivo de que veio, e quando: juntos dizem de qual importação é.
  TextColumn get fileHash => text()();
  DateTimeColumn get importedAt => dateTime()();

  /// O lugar no arquivo.
  IntColumn get position => integer().withDefault(const Constant(0))();

  /// "2021-03-14", "2021-03" ou "2021". Texto, e não data: guarda só o que se sabia.
  TextColumn get day => text().nullable()();
  TextColumn get time => text().nullable()();
  TextColumn get whenText => text().nullable()();
  IntColumn get page => integer().nullable()();
  IntColumn get pages => integer().nullable()();
  RealColumn get percent => real().nullable()();
  TextColumn get status => text().nullable()();
  TextColumn get reaction => text().nullable()();
  TextColumn get comment => text().nullable()();
  BoolColumn get partial => boolean().withDefault(const Constant(false))();
  TextColumn get note => text().nullable()();
}

@DataClassName('TagRow')
class Tags extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();

  /// Código das que vieram com o app: continua o mesmo se a pessoa muda o nome.
  TextColumn get code => text().nullable()();

  /// Dimensão ou grupo. Nulo = tag livre, das que a pessoa cria como quer; com
  /// categoria, é uma classificação.
  IntColumn get categoryId => integer().nullable()();

  /// A mais ampla de que esta faz parte (Soneto faz parte de Poesia).
  IntColumn get broaderId => integer().nullable()();
  TextColumn get hint => text().nullable()();

  /// Desativada: some do app, mas os livros guardam a ligação.
  BoolColumn get hidden => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// Dimensões das classificações (sem [parentId]) e os grupos dentro delas.
@DataClassName('TagCategoryRow')
class TagCategories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get code => text().nullable()();
  TextColumn get name => text()();
  IntColumn get parentId => integer().nullable()();
  BoolColumn get hidden => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

@DataClassName('BookTagRow')
class BookTags extends Table {
  IntColumn get bookId => integer().references(Books, #id, onDelete: KeyAction.cascade)();
  IntColumn get tagId => integer().references(Tags, #id, onDelete: KeyAction.cascade)();
  @override
  Set<Column> get primaryKey => {bookId, tagId};
}

@DataClassName('CollectionRow')
class Collections extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  DateTimeColumn get createdAt => dateTime()();

  /// 'favorites' na que o coração enche (só uma); nulo nas outras.
  TextColumn get kind => text().nullable()();

  /// Mostrada como ranking: os livros valem pela posição.
  BoolColumn get ranked => boolean().withDefault(const Constant(false))();
}

@DataClassName('CollectionBookRow')
class CollectionBooks extends Table {
  IntColumn get collectionId => integer().references(Collections, #id, onDelete: KeyAction.cascade)();
  IntColumn get bookId => integer().references(Books, #id, onDelete: KeyAction.cascade)();

  /// O lugar na coleção, a partir de 0, pode ter vãos. Guardado também quando ela
  /// não está como ranking, para a ordem não se perder.
  IntColumn get position => integer().withDefault(const Constant(0))();
  @override
  Set<Column> get primaryKey => {collectionId, bookId};
}

/// Estante física (móvel). `code` é o prefixo do identificador (ex.: LF).
@DataClassName('BookcaseRow')
class Bookcases extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get code => text().unique()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// Prateleira dentro de uma estante (rótulo A1, B2…).
@DataClassName('ShelfRow')
class Shelves extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get bookcaseId => integer().references(Bookcases, #id, onDelete: KeyAction.cascade)();
  TextColumn get label => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  @override
  List<Set<Column>> get uniqueKeys => [
        {bookcaseId, label},
      ];
}

/// Uma localização por livro (exemplares múltiplos: decisão adiada, Consulta 6).
/// Unicidade (prateleira, posição) garantida por índice criado na migração.
@DataClassName('LocationRow')
class BookLocations extends Table {
  IntColumn get bookId => integer().references(Books, #id, onDelete: KeyAction.cascade)();
  IntColumn get shelfId => integer().references(Shelves, #id, onDelete: KeyAction.cascade)();
  IntColumn get position => integer()();

  /// v13: como o livro está posto. Nulo = em pé, o comum; h = deitado, numa pilha ao
  /// lado dos outros; hv = deitado em cima dos que estão em pé.
  TextColumn get pose => text().nullable()();
  @override
  Set<Column> get primaryKey => {bookId};
}

@DataClassName('SettingRow')
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  @override
  Set<Column> get primaryKey => {key};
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

@DriftDatabase(tables: [
  Books,
  MetadataCache,
  PendingLookups,
  Reads,
  ReadingSessions,
  PageMarks,
  Loans,
  Notes,
  SkoobEntries,
  Tags,
  TagCategories,
  BookTags,
  Collections,
  CollectionBooks,
  Bookcases,
  Shelves,
  BookLocations,
  AppSettings,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? _openOnDevice());

  /// As tabelas que mudaram, ditas na hora em que a gravação termina ([tableUpdates]
  /// só avisa um pouco depois, e quem relê em seguida poderia não saber).
  Stream<Set<TableUpdate>> get changed => streamQueries.updatesForSync(const TableUpdateQuery.any());

  /// SQLite embarcado (sqlite3_flutter_libs), em isolate de segundo plano:
  /// mesma versão do SQLite em todos os aparelhos, sem depender do SQLite do sistema.
  static QueryExecutor _openOnDevice() => LazyDatabase(() async {
        final dir = await getApplicationDocumentsDirectory();
        return NativeDatabase.createInBackground(
          File(p.join(dir.path, 'biblioteca.sqlite')),
          setup: keepBeforeUpgrade(p.join(dir.path, 'backups')),
        );
      });

  /// Antes de uma versão nova mexer no banco, guarda em [folder] uma cópia do
  /// arquivo como ele estava. Ficam as duas últimas. Se não houver espaço, a
  /// atualização segue: ela mesma volta atrás se algo falhar.
  static void Function(Database) keepBeforeUpgrade(String folder) => (db) {
        final was = db.userVersion;
        if (was <= 0 || was >= currentVersion) return;
        try {
          Directory(folder).createSync(recursive: true);
          final to = File(p.join(folder, 'antes-da-versao-$currentVersion.sqlite')), part = File('${to.path}.parcial');
          if (part.existsSync()) part.deleteSync();
          db.execute('VACUUM INTO ?', [part.path]);
          part.renameSync(to.path);
          final old = [
            for (final f in Directory(folder).listSync().whereType<File>())
              if (RegExp(r'antes-da-versao-(\d+)\.sqlite$').firstMatch(f.path) case final m?) (int.parse(m[1]!), f),
          ]..sort((a, b) => b.$1.compareTo(a.$1));
          for (final (_, f) in old.skip(2)) {
            f.deleteSync();
          }
        } on Object {/* sem a cópia, a migração continua sendo tudo ou nada */}
      };

  static const currentVersion = 16;

  @override
  int get schemaVersion => currentVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
          await _indexByBook();
        },
        onCreate: (m) => transaction(() async {
          await m.createAll();
          await _createIsbnIndex();
          await _createLocationIndex();
          await seedVocabulary(this);
        }),
        // Tudo ou nada, com o número da versão junto: fechar o app no meio não
        // pode deixar um banco que não se abre mais.
        onUpgrade: (m, from, to) => transaction(() async {
          if (from > to) throw StateError('Este banco é de uma versão mais nova do Biblio.');
          if (from < 2) {
            // Livros já cadastrados na v1 são preservados: só colunas novas
            // (com padrão) e tabelas novas.
            await _add(m, books, books.rating);
            await _add(m, books, books.seriesName);
            await _add(m, books, books.seriesIndex);
            await _add(m, books, books.wishlist);
            await _add(m, books, books.acquisition);
            await _add(m, books, books.price);
            await _add(m, books, books.acquiredAt);
            await _add(m, books, books.dueAt);
            await m.createTable(reads);
            await m.createTable(readingSessions);
            await m.createTable(notes); // já nasce com as colunas da v4
            await m.createTable(tags);
            await m.createTable(bookTags);
            await m.createTable(collections);
            await m.createTable(collectionBooks);
            await m.createTable(bookcases);
            await m.createTable(shelves);
            await m.createTable(bookLocations);
            await m.createTable(appSettings);
            await _createLocationIndex();
          }
          if (from < 3) {
            await m.createTable(pageMarks); // idem
          }
          if (from < 4) {
            await _add(m, books, books.format);
            await _add(m, books, books.originalLanguage);
            await _add(m, books, books.translators);
            await _add(m, books, books.coverColor);
            // Tabelas criadas nos passos acima já têm as colunas novas.
            if (from >= 3) await _add(m, pageMarks, pageMarks.undated);
            if (from >= 2) {
              await _add(m, notes, notes.reviewLevel);
              await _add(m, notes, notes.reviewedAt);
              await _add(m, notes, notes.nextReviewAt);
            }
            await m.createTable(loans);
          }
          if (from < 5) {
            await _add(m, books, books.originCountry);
            await _add(m, books, books.originalYear);
            if (from >= 2) await _add(m, reads, reads.yearOnly);
          }
          if (from < 6) {
            if (from >= 2) {
              await _add(m, readingSessions, readingSessions.percent);
              await _add(m, readingSessions, readingSessions.comment);
            }
            // A leitura de uma marca passa a poder faltar: só refazendo a tabela.
            if (from >= 3) await m.alterTable(TableMigration(pageMarks, newColumns: [pageMarks.percent, pageMarks.comment, pageMarks.mood, pageMarks.quote]));
          }
          if (from < 7) {
            await m.createTable(tagCategories);
            if (from >= 2) {
              for (final c in [tags.code, tags.categoryId, tags.broaderId, tags.hint, tags.hidden, tags.sortOrder]) {
                await _add(m, tags, c);
              }
            }
            await seedVocabulary(this);
          } else if (from < 8) {
            // Nada muda nas tabelas: o vocabulário cresceu.
            await seedVocabulary(this, growing: true);
          }
          if (from < 9) {
            for (final c in [books.digital, books.digitalBought, books.digitalPrice, books.digitalAt]) {
              await _add(m, books, c);
            }
            if (from >= 2) await _add(m, readingSessions, readingSessions.mood);
            // Antes da v6 a tabela acabou de ser refeita, já com a coluna.
            if (from >= 6) await _add(m, pageMarks, pageMarks.mood);
            await splitPossession();
          }
          if (from < 10) {
            if (from >= 2) await _add(m, reads, reads.startKnown);
            await markUnknownStarts();
          }
          if (from < 11) {
            if (from >= 2) {
              await _add(m, collections, collections.kind);
              await _add(m, collections, collections.ranked);
              await _add(m, collectionBooks, collectionBooks.position);
            }
            await orderCollections();
          }
          if (from < 12) await m.createTable(skoobEntries);
          if (from < 13) {
            await _add(m, books, books.spineColor);
            if (from >= 2) {
              await _add(m, reads, reads.rating);
              await _add(m, reads, reads.medium);
              await _add(m, readingSessions, readingSessions.quote);
              await _add(m, bookLocations, bookLocations.pose);
            }
            if (from >= 6) await _add(m, pageMarks, pageMarks.quote);
            await rateReads();
          }
          if (from < 14) await _add(m, books, books.edition);
          // Até a v14 o banco não aceitava dois exemplares com o mesmo ISBN.
          if (from < 15) {
            await customStatement('DROP INDEX IF EXISTS idx_books_isbn13');
            await _createIsbnIndex();
          }
          if (from < 16) {
            await _add(m, books, books.pageSeconds);
            await _add(m, books, books.wholeSeconds);
          }
          await customStatement('PRAGMA user_version = $to');
        }),
      );

  /// Só para achar depressa: quem tem dois exemplares do mesmo ISBN cadastra os dois.
  Future<void> _createIsbnIndex() => customStatement('CREATE INDEX idx_books_isbn13 ON books(isbn13) WHERE isbn13 IS NOT NULL');

  /// Uma coluna que já está lá (de uma atualização interrompida numa versão
  /// anterior do app) não é erro.
  Future<void> _add(Migrator m, TableInfo<Table, dynamic> t, GeneratedColumn<Object> c) async {
    final has = await customSelect('PRAGMA table_info("${t.actualTableName}")').get();
    if (!has.any((r) => r.read<String>('name') == c.name)) await m.addColumn(t, c);
  }

  /// Até a v12 a nota era só do livro, e valia para todas as leituras dele. Passa a
  /// cada leitura terminada a nota que ela já mostrava, e assim nenhum ano muda de
  /// número; sem nenhuma terminada, à mais recente. Leitura largada não ganha nota que
  /// a pessoa não deu. Serve à migração, às cópias antigas e às importações.
  Future<void> rateReads([Iterable<int>? only]) async {
    final which = only == null ? '' : ' AND b.id IN (${only.join(',')})';
    const none = 'NOT EXISTS (SELECT 1 FROM reads x WHERE x.book_id = b.id AND x.rating IS NOT NULL)';
    final rated = await customSelect('SELECT b.id AS id, b.rating AS rating FROM books b WHERE b.rating IS NOT NULL AND $none$which').get();
    for (final b in rated) {
      final id = b.read<int>('id'), v = b.read<double>('rating');
      final n = await customUpdate("UPDATE reads SET rating = ? WHERE book_id = ? AND status = 'done'",
          variables: [Variable(v), Variable(id)], updates: {reads});
      if (n > 0) continue;
      await customUpdate('UPDATE reads SET rating = ? WHERE id = (SELECT id FROM reads WHERE book_id = ? ORDER BY started_at DESC, id DESC LIMIT 1)',
          variables: [Variable(v), Variable(id)], updates: {reads});
    }
  }

  /// Até a v10, as coleções não tinham ordem nem a dos favoritos: os livros ficam na
  /// ordem em que entraram, e uma coleção já chamada Favoritos passa a ser a do
  /// coração. Serve à migração e às cópias antigas.
  Future<void> orderCollections() async {
    await customStatement('UPDATE collection_books SET position = (SELECT COUNT(*) FROM collection_books x '
        'WHERE x.collection_id = collection_books.collection_id AND x.rowid < collection_books.rowid)');
    final all = await customSelect("SELECT id, name FROM collections ORDER BY id").get();
    for (final c in all) {
      if (!isFavoritesName(c.read<String>('name'))) continue;
      await customStatement("UPDATE collections SET kind = '$kFavoritesKind' WHERE id = ${c.read<int>('id')}");
      break;
    }
  }

  /// Até a v9, "não sei quando comecei" era o início igual ao término, ou sem data
  /// nenhuma. Serve à migração e às cópias antigas.
  Future<void> markUnknownStarts() =>
      customStatement("UPDATE reads SET start_known = 0 WHERE started_at = finished_at OR started_at < CAST(strftime('%s', '1901-01-01') AS INTEGER)");

  /// Até a v8, "Quero ler" também queria dizer "não tenho", e o livro digital era
  /// um livro como os outros, com o formato anotado. Passa cada fato para o seu
  /// lugar, sem mudar o que a pessoa disse. Serve à migração e às cópias antigas.
  Future<void> splitPossession() async {
    // Desejado, sem leitura nem lugar na estante: o "tenho" era só o valor inicial.
    const onlyWished = "wishlist = 1 AND acquisition = 'owned' AND id NOT IN (SELECT book_id FROM reads) "
        'AND id NOT IN (SELECT book_id FROM book_locations)';
    await customStatement("UPDATE books SET acquisition = 'none' WHERE $onlyWished");
    await customStatement("UPDATE books SET digital = 'other' WHERE format IN ('ebook', 'audio') AND acquisition IN ('owned', 'purchased')");
    // Com lugar na estante ou já emprestado a alguém, há também um exemplar impresso.
    await customStatement(
      'UPDATE books SET digital_bought = CASE WHEN acquisition = \'purchased\' OR price IS NOT NULL THEN 1 END, '
      "digital_price = price, digital_at = acquired_at, acquisition = 'none', price = NULL, acquired_at = NULL "
      'WHERE digital IS NOT NULL AND id NOT IN (SELECT book_id FROM book_locations) AND id NOT IN (SELECT book_id FROM loans)',
    );
  }

  /// Achar o que é de um livro sem percorrer a tabela inteira: com dez anos de
  /// registros, mudar ou desfazer vários livros de uma vez levava segundos. Não mudam
  /// dado nenhum; sem eles o app só fica mais lento, e por isso uma falha não impede
  /// de abrir a biblioteca.
  Future<void> _indexByBook() async {
    try {
      for (final (table, column) in const [
        ('reads', 'book_id'),
        ('reading_sessions', 'book_id'),
        ('reading_sessions', 'read_id'),
        ('page_marks', 'book_id'),
        ('page_marks', 'read_id'),
        ('notes', 'book_id'),
        ('loans', 'book_id'),
        ('skoob_entries', 'book_id'),
        ('book_tags', 'tag_id'),
        ('collection_books', 'book_id'),
      ]) {
        await customStatement('CREATE INDEX IF NOT EXISTS idx_${table}_$column ON $table($column)');
      }
    } on Object {/* fica como antes */}
  }

  Future<void> _createLocationIndex() => customStatement(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_location_slot '
        'ON book_locations(shelf_id, position)',
      );
}
