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
///
/// Com [growing], chega só o que o vocabulário ganhou depois da primeira versão: o
/// que falta dela foi excluído pela pessoa, e continua excluído.
Future<void> seedVocabulary(AppDatabase db, {bool growing = false}) => db.transaction(() async {
      final cats = {for (final c in await db.select(db.tagCategories).get()) if (c.code != null) c.code!: c.id};
      final had = {...cats.keys};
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

      // As da pessoa continuam no fim de cada grupo, depois das que chegam.
      if (growing) await db.customStatement('UPDATE tags SET sort_order = sort_order + 1000 WHERE code IS NULL AND category_id IS NOT NULL');

      final fresh = <SeedTag>[];
      for (final (di, d) in kVocabulary.indexed) {
        // Dimensão que a pessoa excluiu não volta por causa de uma ampliação.
        if (growing && !had.contains(d.code)) continue;
        final root = await category(d.code, d.name, di);
        var order = 0;
        for (final (gi, g) in d.groups.indexed) {
          final code = '${d.code}.${g.code}';
          final gone = growing && !had.contains(code) && _firstGroups.contains(code);
          final home = gone ? root : await category(code, g.name, gi, parent: root);
          if (growing) await (db.update(db.tagCategories)..where((c) => c.id.equals(home) & c.code.equals(code))).write(TagCategoriesCompanion(sortOrder: Value(gi)));
          for (final t in g.tags) {
            order++;
            if (byCode[t.code] case final id?) {
              // As que ainda estão soltas na dimensão entram no grupo novo, e todas
              // seguem a ordem de hoje. O que a pessoa mudou de lugar fica onde está.
              if (growing) {
                await (db.update(db.tags)..where((x) => x.id.equals(id))).write(TagsCompanion(sortOrder: Value(order)));
                if (!_firstGroups.contains(code)) {
                  await (db.update(db.tags)..where((x) => x.id.equals(id) & x.categoryId.equals(root))).write(TagsCompanion(categoryId: Value(home)));
                }
              }
              continue;
            }
            if (growing && kFirstVocabulary.contains(t.code)) continue;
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

/// Os grupos que a primeira versão já tinha.
const _firstGroups = {
  'area.natureza', 'area.conhecimento', 'genero.prosa', 'genero.poesia_teatro', 'genero.narrativos', //
  'tema.existencia', 'tema.sociedade', 'tema.natureza_ciencia', 'tema.cultura',
};
