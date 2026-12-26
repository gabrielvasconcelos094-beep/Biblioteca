import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:isbn_core/isbn_core.dart';
import 'package:provider/provider.dart';

import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/book_repository.dart';
import '../../data/library_store.dart';
import '../../domain/goals.dart' show goalKey;
import '../../domain/collections.dart';
import '../../domain/found_data.dart';
import '../../domain/snapshot.dart';
import '../../services/auto_backup.dart';
import '../../services/catch_up.dart';
import '../books/finish_sheet.dart';
import '../classes/class_picker.dart';
import '../goals/goals_page.dart' show maybeCelebrateYearGoal;
import '../organize/collection_page.dart' show collectionIcon;
import '../shelves/shelf_picker.dart';

/// Barra que substitui a busca enquanto há livros selecionados.
class BulkBar extends StatelessWidget {
  /// Selecionados, na ordem em que aparecem na lista.
  final List<int> ids;
  final int total;

  /// Aberta numa coleção: dá para tirar os livros dela.
  final int? collectionId;
  final VoidCallback onAll, onClear;
  const BulkBar({super.key, required this.ids, required this.total, this.collectionId, required this.onAll, required this.onClear});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final p = context.pal;
    final now = DateTime.now();
    // O ano seguinte está sempre aberto: sem meta ainda, os livros ficam guardados.
    final goalYears = [if (store.yearGoal(now.year, now: now) != null) now.year, now.year + 1];

    /// Faz a mudança em todos, avisa com "Desfazer" e sai da seleção.
    Future<void> apply(String said, Future<void> Function() action) async {
      final messenger = ScaffoldMessenger.of(context);
      final undo = await store.undoableAll(ids, action);
      onClear();
      undoSnack(messenger, said, undo);
    }

    final n = plural(ids.length, 'livro', 'livros');
    final many = ids.length > 1;

    Future<void> status() async {
      final st = await showSheet<BookStatus>(
        context: context,
        builder: (ctx) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
              child: Text('Mudar a situação de $n',
                  style: ctx.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: ctx.pal.text))),
            ),
            for (final (st, icon, sub) in const [
              (BookStatus.done, Icons.check, null),
              (BookStatus.reading, Icons.play_arrow, null),
              (BookStatus.wishlist, Icons.bookmark_border, 'Só os que você ainda não começou'),
              (BookStatus.paused, Icons.pause, 'Só os que estão em leitura'),
              (BookStatus.gaveUp, Icons.flag_outlined, 'Os já lidos ficam como estão'),
              (BookStatus.notStarted, Icons.inventory_2_outlined, 'Sem marca nenhuma. Apaga a leitura mais recente, se houver'),
            ])
              ListTile(
                leading: Icon(icon),
                title: Text(statusLabel(st)),
                subtitle: sub == null ? null : Text(sub),
                onTap: () => Navigator.pop(ctx, st),
              ),
            const SizedBox(height: 8),
          ]),
        ),
      );
      if (st == null || !context.mounted) return;
      if (st == BookStatus.done) {
        final d = await askFinishDate(context, many: many);
        if (d == null || !context.mounted) return;
        final s = store.snap;
        await apply(many ? '${ids.length} livros marcados como lidos.' : 'Marcado como lido.', () async {
          for (final id in ids) {
            final current = s.statusOf(s.book(id)!);
            // Em leitura: conclui essa leitura. Já lido: fica como está.
            if (current == BookStatus.done) continue;
            await store.finishRead(id, at: d.date, yearOnly: d.yearOnly, start: d.start);
          }
        });
        if (context.mounted) await maybeCelebrateYearGoal(context);
        return;
      }
      // Quem já começou ou leu não volta a "quero ler": a mensagem conta os outros.
      // Voltar a "na estante" apaga leituras: com histórico no meio, pergunta antes.
      final lost = st != BookStatus.notStarted ? 0 : ids.where((id) => store.snap.readsOf(id).isNotEmpty).length;
      if (lost > 0) {
        final ok = await confirmDialog(
          context,
          'Apagar ${lost == 1 ? 'uma leitura' : '$lost leituras'}?',
          '${lost == 1 ? 'Um destes livros tem leitura registrada: a mais recente dele sai' : 'Destes livros, $lost têm leitura registrada: a mais recente de cada um sai'} do histórico, com as datas e o progresso. '
              'Os comentários ficam no diário.',
          ok: 'Apagar e mudar',
        );
        if (!ok || !context.mounted) return;
      }
      bool fits(int id) {
        final now = store.snap.statusOf(store.snap.book(id)!);
        return switch (st) {
          BookStatus.wishlist => store.snap.readsOf(id).isEmpty,
          BookStatus.paused => now == BookStatus.reading,
          BookStatus.gaveUp => now != BookStatus.done,
          _ => true,
        };
      }

      final to = [for (final id in ids) if (fits(id)) id];
      if (to.isEmpty) {
        toast(context, switch (st) {
          BookStatus.paused => many ? 'Nenhum destes livros está em leitura: nada mudou.' : 'Este livro não está em leitura: nada mudou.',
          BookStatus.gaveUp => many ? 'Estes livros já foram lidos: nada mudou.' : 'Este livro já foi lido: nada mudou.',
          _ => many ? 'Estes livros já foram começados: nada mudou.' : 'Este livro já foi começado: nada mudou.',
        });
        return;
      }
      // Quem está na lista de uma meta segue em "Quero ler": diz-se por quê.
      final kept = st != BookStatus.notStarted ? 0 : to.where(store.snap.planned.contains).length;
      final why = kept == 0 ? '' : ' ${kept == 1 ? 'Um segue' : '$kept seguem'} em “Quero ler”, por estar${kept == 1 ? '' : 'em'} numa meta.';
      await apply('${plural(to.length, 'livro', 'livros')}: ${statusLabel(st).toLowerCase()}.$why', () async {
        for (final id in to) {
          await store.setStatus(id, st);
        }
      });
    }

    Future<void> place() async {
      final pick = await showShelfPicker(context, title: 'Onde ${many ? 'estes livros ficam' : 'este livro fica'}?', allowNone: true);
      if (pick == null || !context.mounted) return;
      final sh = pick.shelfId == null ? null : store.snap.shelf(pick.shelfId!);
      await apply(sh == null ? '$n sem lugar definido.' : '$n em ${shelfName(store.snap, sh)}.', () async {
        for (final id in ids) {
          pick.shelfId == null ? await store.removeLocation(id) : await store.assignLocation(id, pick.shelfId!);
        }
      });
      if (pick.shelfId != null) await store.setLastShelfId(pick.shelfId!);
    }

    /// Ter o livro é uma coisa; a leitura, outra: aqui a situação não muda.
    Future<void> own() async {
      final pick = await showSheet<(String, bool?, Value<String?>)>(
        context: context,
        builder: (ctx) => SafeArea(
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
                child: Text('${many ? 'Estes livros estão' : 'Este livro está'} no seu acervo?',
                    style: ctx.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: ctx.pal.text))),
              ),
              for (final (icon, label, sub, said, print, digital) in const [
                (Icons.shelves, 'Na estante', 'Tenho o impresso', 'no acervo físico', true, Value<String?>.absent()),
                (Icons.tablet_android_outlined, 'No Kindle', null, 'no Kindle', null, Value<String?>('kindle')),
                (Icons.phone_android, 'Em outro formato digital', null, 'no acervo digital', null, Value<String?>('other')),
                (Icons.remove_circle_outline, 'Não tenho o impresso', 'Libera o lugar na estante', 'fora do acervo físico', false, Value<String?>.absent()),
                (Icons.phonelink_erase, 'Não tenho o digital', null, 'fora do acervo digital', null, Value<String?>(null)),
              ])
                ListTile(
                  leading: Icon(icon),
                  title: Text(label),
                  subtitle: sub == null ? null : Text(sub),
                  onTap: () => Navigator.pop(ctx, (said, print, digital)),
                ),
              const SizedBox(height: 8),
            ]),
          ),
        ),
      );
      if (pick == null || !context.mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      final undo = await store.setPossession(ids, print: pick.$2, digital: pick.$3);
      onClear();
      undoSnack(messenger, '$n ${pick.$1}.', undo);
    }

    Future<void> tags() async {
      final names = await showSheet<Set<String>>(
          context: context, builder: (_) => _TagSheet(title: 'Tags para $n'));
      if (names == null || names.isEmpty) return;
      await apply('${names.map((t) => '#$t').join(', ')} em $n.', () => store.addTags(ids, names));
    }

    Future<void> classes() async {
      final picked = await pickClasses(context, title: 'Classificar $n', canCreate: true, ok: (_) => 'Pôr em $n');
      if (picked == null || picked.isEmpty || !context.mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      final undo = await store.changeTags({for (final id in ids) id: (add: picked, remove: const <int>{})});
      onClear();
      undoSnack(messenger, '${plural(picked.length, 'classificação', 'classificações')} em $n.', undo);
    }

    final loved = ids.isNotEmpty && ids.every(store.snap.isFavorite);
    Future<void> favorite() =>
        apply(loved ? '$n fora dos favoritos.' : '$n em ${store.snap.favorites?.name ?? 'Favoritos'}.', () => store.setFavorite(ids, !loved));

    final here = collectionId == null ? null : store.snap.collection(collectionId!);
    Future<void> leave() => apply('$n fora de ${here!.name}.', () => store.removeFromCollection(here.id, ids));

    Future<void> collection() async {
      final s = store.snap;
      final id = await showSheet<int>(
        context: context,
        builder: (ctx) => SafeArea(
          child: ListView(shrinkWrap: true, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
              child: Text('Pôr em qual coleção?',
                  style: ctx.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: ctx.pal.text))),
            ),
            for (final c in s.collections)
              ListTile(
                leading: Icon(collectionIcon(c)),
                title: Text(c.name),
                subtitle: Text(plural(s.booksInCollection(c.id).length, 'livro', 'livros')),
                onTap: () => Navigator.pop(ctx, c.id),
              ),
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('Nova coleção'),
              onTap: () async {
                final name = await askText(ctx, 'Nova coleção', label: 'Nome', ok: 'Criar');
                if (name == null) return;
                final id = await store.createCollection(name);
                if (ctx.mounted) Navigator.pop(ctx, id);
              },
            ),
            const SizedBox(height: 8),
          ]),
        ),
      );
      if (id == null) return;
      await store.reload();
      final name = store.snap.collections.where((c) => c.id == id).firstOrNull?.name ?? 'coleção';
      await apply('$n em $name.', () => store.addBooksToCollection(id, ids));
    }

    Future<void> goal(int year) async {
      final messenger = ScaffoldMessenger.of(context);
      final before = store.yearGoal(year), kept = store.setting(goalKey('list', year));
      for (final id in ids) {
        await store.addToYearGoalList(year, id);
      }
      onClear();
      undoSnack(messenger, before == null ? '$n para a meta de $year, quando você a criar.' : '$n na meta de $year.', () async {
        if (before != null) return store.saveYearGoal(before);
        kept == null ? await store.removeSetting(goalKey('list', year)) : await store.putSetting(goalKey('list', year), kept);
      });
    }

    /// Pergunta às fontes o que falta; só entra no que está em branco.
    Future<void> complete() async {
      final messenger = ScaffoldMessenger.of(context);
      final repo = context.read<BookRepository>();
      final catchUp = context.read<CatchUp>();
      final asks = [
        for (final id in ids)
          if (store.snap.book(id) case final b? when b.isbn13 != null && (onlyIsbn(b) || missingData(b).isNotEmpty))
            if (parseManual(b.isbn13!) case IsbnAccepted(:final isbn)) isbn,
      ];
      if (asks.isEmpty) {
        toast(context, 'Nada a buscar: ou a ficha está completa, ou falta o ISBN.');
        return;
      }
      for (final isbn in asks) {
        await repo.addPending(isbn);
      }
      onClear();
      unawaited(catchUp.run(force: true));
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text('Buscando o que falta em ${plural(asks.length, 'livro', 'livros')}. Só entra o que está em branco.')));
    }

    Future<void> delete() async {
      if (!await confirmDialog(context, 'Excluir $n?', 'As leituras, sessões e notas vão junto. Logo depois ainda dá para desfazer.',
          ok: 'Excluir')) {
        return;
      }
      if (!context.mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      final auto = context.read<AutoBackup?>();
      if (ids.length >= 5 && auto != null) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('Guardando uma cópia antes de excluir'), duration: Duration(seconds: 30)));
        try {
          await auto.protect(BackupReason.delete);
        } on Object {
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(const SnackBar(content: Text('Não deu para guardar uma cópia antes. Nada foi excluído.')));
          return;
        }
        messenger.hideCurrentSnackBar();
      }
      final undo = await store.deleteBooks(ids);
      onClear();
      undoSnack(messenger, many ? '${ids.length} livros excluídos.' : 'Livro excluído.', undo);
    }

    return Column(mainAxisSize: MainAxisSize.min, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 8, 10, 0),
        child: Row(children: [
          IconButton(tooltip: 'Sair da seleção', onPressed: onClear, icon: const Icon(Icons.close)),
          Expanded(
            child: Text(many ? '${ids.length} selecionados' : '1 selecionado',
                style: context.display(TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: p.text))),
          ),
          if (ids.length < total) TextButton(onPressed: onAll, child: Text('Selecionar os $total')),
        ]),
      ),
      SizedBox(
        height: 52,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
          child: Row(children: [
            for (final (icon, label, go) in [
              if (here != null && here.kind != kFavoritesKind) (Icons.remove_circle_outline, 'Tirar da coleção', leave),
              (Icons.swap_horiz, 'Situação', status),
              (loved ? Icons.heart_broken_outlined : Icons.favorite_border, loved ? 'Tirar dos favoritos' : 'Favoritar', favorite),
              (Icons.inventory_2_outlined, 'Acervo', own),
              (Icons.place_outlined, 'Lugar', place),
              (Icons.category_outlined, 'Classificar', classes),
              (Icons.sell_outlined, 'Tags', tags),
              (Icons.collections_bookmark_outlined, 'Coleção', collection),
              for (final y in goalYears) (Icons.flag_outlined, 'Meta de $y', () => goal(y)),
              (Icons.travel_explore, 'Buscar dados', complete),
              (Icons.delete_outline, 'Excluir', delete),
            ])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ActionChip(avatar: Icon(icon, size: 18), label: Text(label), onPressed: ids.isEmpty ? null : go),
              ),
          ]),
        ),
      ),
    ]);
  }
}

class _TagSheet extends StatefulWidget {
  final String title;
  const _TagSheet({required this.title});
  @override
  State<_TagSheet> createState() => _TagSheetState();
}

class _TagSheetState extends State<_TagSheet> {
  final _c = TextEditingController();
  final _picked = <String>{};

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _add() {
    final t = _c.text.trim().replaceFirst(RegExp('^#'), '');
    if (t.isEmpty) return;
    setState(() {
      _picked.add(t);
      _c.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final names = {for (final t in s.freeTags) t.name, ..._picked};
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.title, style: context.display(TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: context.pal.text))),
          const SizedBox(height: 10),
          TextField(
            controller: _c,
            onSubmitted: (_) => _add(),
            decoration: InputDecoration(
              labelText: 'Nova tag',
              suffixIcon: IconButton(tooltip: 'Criar tag', icon: const Icon(Icons.add), onPressed: _add),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 2, children: [
            for (final t in names)
              FilterChip(
                label: Text('#$t'),
                selected: _picked.contains(t),
                showCheckmark: false,
                onSelected: (v) => setState(() => v ? _picked.add(t) : _picked.remove(t)),
              ),
          ]),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () {
              _add();
              Navigator.pop(context, _picked);
            },
            child: const Text('Pôr nas tags'),
          ),
        ]),
      ),
    );
  }
}
