import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/undo.dart';
import '../../core/widgets.dart';
import '../../data/library_store.dart';
import '../../domain/classes.dart' show withoutClasses;
import '../../domain/name_answer.dart';
import '../../domain/origins.dart' show withoutOrigin;
import '../../domain/record_answer.dart';
import '../classes/ai_classes_page.dart';
import '../classes/class_picker.dart' show openPage;
import '../settings/ai_review.dart' show originsRewritten;
import '../settings/pack_request_page.dart';
import '../stats/ai_origins_page.dart';
import 'ai_names_page.dart';
import 'ai_records_page.dart';

/// Tudo o que se pode fazer com a ajuda de uma IA, num lugar só. Cada coisa continua
/// também onde já estava.
class AiHubPage extends StatelessWidget {
  const AiHubPage({super.key});

  /// País e ano: quem grava é quem chamou a página.
  static Future<void> _origins(BuildContext context) async {
    final store = context.read<LibraryStore>(), messenger = ScaffoldMessenger.of(context);
    final r = await Navigator.of(context).push(MaterialPageRoute<CheckedOrigins>(builder: (_) => const AiOriginsPage()));
    if (r == null) return;
    final undo = await store.fillOrigins(r.found, byHand: r.byHand);
    await store.reload();
    originsRewritten.value++;
    undoSnack(messenger, 'País e ano preenchidos em ${plural(r.found.length, 'livro', 'livros')}.', () async {
      await undo();
      await store.reload();
      originsRewritten.value++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<LibraryStore>().snap;
    final p = context.pal;
    const topics = {RecordTopic.series, RecordTopic.translators, RecordTopic.pages, RecordTopic.publisher, RecordTopic.original};
    final gaps = booksToOrganize(s, topics).length, origin = withoutOrigin(s).length, classes = withoutClasses(s).length;
    Widget line(IconData icon, String title, String about, String state, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: SoftCard(
            onTap: onTap,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, color: p.primary),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: context.display(TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: p.text))),
                  const SizedBox(height: 2),
                  Text(about, style: TextStyle(color: p.muted, height: 1.35)),
                  const SizedBox(height: 6),
                  Text(state, style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
                ]),
              ),
              Icon(Icons.chevron_right, color: p.muted),
            ]),
          ),
        );
    return Scaffold(
      appBar: ClothBar(title: const Text('Organizar com IA')),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 18, 16, bottomGap(context, 24)), children: [
        Text('O Biblio escreve o pedido, você o leva à IA que preferir e traz a resposta. Nada muda sem a sua conferência.',
            style: TextStyle(color: p.text, fontSize: 15.5, height: 1.45)),
        const SizedBox(height: 18),
        line(Icons.fact_check_outlined, 'Completar as fichas', 'Série e volume, tradução, páginas, editora e idioma original, num pedido só. Arruma também os títulos que trazem a série no nome.',
            gaps == 0 ? 'Tudo verificado' : plural(gaps, 'livro para verificar', 'livros para verificar'), () => openPage(context, const AiRecordsPage())),
        line(Icons.people_outline, 'Autores e editoras', 'O mesmo nome escrito de dois jeitos, ou com erro, passa a ser um só em todos os livros.',
            '${plural(nameCounts(s, NameKind.person).length, 'autor', 'autores')} e ${plural(nameCounts(s, NameKind.publisher).length, 'editora', 'editoras')}', () => openPage(context, const AiNamesPage())),
        line(Icons.public, 'Países e anos', 'De onde é cada obra e quando foi escrita, para o mapa e a linha do tempo.',
            origin == 0 ? 'Todos preenchidos' : plural(origin, 'livro sem país ou ano', 'livros sem país ou ano'), () => _origins(context)),
        line(Icons.category_outlined, 'Temas e gêneros', 'Gêneros, movimentos, temas e estilos, com o seu vocabulário.',
            classes == 0 ? 'Todos classificados' : plural(classes, 'livro sem classificação', 'livros sem classificação'), () => openPage(context, const AiClassesPage())),
        line(Icons.library_add_outlined, 'Trazer livros e coleções', 'Diga o que procura, como “coleção da Pinard”, e marque na lista os que você tem.', 'Vários livros de uma vez',
            () => openPage(context, const PackRequestPage())),
      ]),
    );
  }
}
