import 'package:drift/drift.dart';

import '../core/text.dart' show fold;
import '../domain/vocabulary.dart';
import 'app_database.dart';

/// Põe no banco o vocabulário que vem com o app, sem repetir o que já está lá.
///
/// Tag livre com o mesmo nome (sem contar acento e maiúscula) vira a
/// classificação e leva os livros junto: "poesia" passa a ser Poesia. Chamado ao
/// criar o banco, ao atualizar, ao restaurar uma cópia antiga e quando a pessoa
/// pede de volta o que excluiu.
Future<void> seedVocabulary(AppDatabase db) => db.transaction(() async {
      final cats = {for (final c in await db.select(db.tagCategories).get()) if (c.code != null) c.code!: c.id};
      Future<int> category(String code, String name, int order, {int? parent}) async => cats[code] ??= await db
          .into(db.tagCategories)
          .insert(TagCategoriesCompanion.insert(code: Value(code), name: name, parentId: Value(parent), sortOrder: Value(order)));

      final byCode = <String, int>{}, byName = <String, List<TagRow>>{};
      for (final t in await db.select(db.tags).get()) {
        if (t.code != null) byCode[t.code!] = t.id;
        (byName[fold(t.name)] ??= []).add(t);
      }
      final uses = <int, int>{};
      for (final l in await db.select(db.bookTags).get()) {
        uses[l.tagId] = (uses[l.tagId] ?? 0) + 1;
      }

      final fresh = <SeedTag>[];
      for (final (di, d) in kVocabulary.indexed) {
        final root = await category(d.code, d.name, di);
        var order = 0;
        for (final (gi, g) in d.groups.indexed) {
          final home = g.code == null ? root : await category('${d.code}.${g.code}', g.name!, gi, parent: root);
          for (final t in g.tags) {
            order++;
            if (byCode.containsKey(t.code)) continue;
            fresh.add(t);
            final same = [...?byName[fold(t.name)]]..sort((a, b) => (uses[b.id] ?? 0).compareTo(uses[a.id] ?? 0));
            // Quem já criou a sua, com categoria, fica com a dela.
            final own = same.where((x) => x.categoryId != null).firstOrNull;
            final keep = own ?? same.firstOrNull;
            for (final x in same) {
              if (x.id == keep?.id || x.categoryId != null) continue;
              await db.customStatement('INSERT OR IGNORE INTO book_tags (book_id, tag_id) SELECT book_id, ${keep!.id} FROM book_tags WHERE tag_id = ${x.id}');
              await (db.delete(db.bookTags)..where((l) => l.tagId.equals(x.id))).go();
              await (db.delete(db.tags)..where((l) => l.id.equals(x.id))).go();
            }
            byCode[t.code] = keep == null
                ? await db.into(db.tags).insert(TagsCompanion.insert(
                    name: t.name, code: Value(t.code), categoryId: Value(home), hint: Value(t.hint), sortOrder: Value(order)))
                : keep.id;
            if (keep != null) {
              await (db.update(db.tags)..where((x) => x.id.equals(keep.id))).write(own != null
                  ? TagsCompanion(code: Value(t.code))
                  : TagsCompanion(name: Value(t.name), code: Value(t.code), categoryId: Value(home), hint: Value(t.hint), sortOrder: Value(order)));
            }
          }
        }
      }
      for (final t in fresh) {
        if (byCode[t.within] case final w?) {
          await (db.update(db.tags)..where((x) => x.id.equals(byCode[t.code]!) & x.broaderId.isNull())).write(TagsCompanion(broaderId: Value(w)));
        }
      }
    });
