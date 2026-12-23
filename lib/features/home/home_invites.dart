import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/app_database.dart';
import '../../data/library_store.dart';
import '../../domain/days.dart';
import '../../domain/snapshot.dart';
import '../../services/catch_up.dart';
import '../add_book/add_book_launcher.dart';
import '../goals/goal_widgets.dart';
import '../goals/goals_page.dart';
import '../settings/import_page.dart';

/// Biblioteca vazia: três caminhos para começar, do mais rápido ao mais completo.
class FirstSteps extends StatelessWidget {
  const FirstSteps({super.key});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget way(IconData i, String title, String sub, VoidCallback go) => InkWell(
          onTap: go,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Row(children: [
              Icon(i, size: 28, color: p.dark ? p.primaryLight : p.primary),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: TextStyle(color: p.text, fontSize: 16, fontWeight: FontWeight.w600)),
                  Text(sub, style: TextStyle(color: p.muted, height: 1.3)),
                ]),
              ),
            ]),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Material(
        color: p.card,
        elevation: 5,
        shadowColor: Colors.black45,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 6),
            child: Text('Qual é o primeiro livro?',
                style: context.display(TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: p.text))),
          ),
          way(Icons.qr_code_scanner, 'Ler o código de barras', 'Aponte a câmera para o ISBN, na contracapa', () => scanAndAdd(context)),
          way(Icons.search, 'Procurar pelo título', 'Sem código: escreva o nome ou o autor', () => searchAndAdd(context)),
          way(Icons.move_to_inbox, 'Trazer uma biblioteca pronta', 'Do Bookmory, Goodreads, StoryGraph ou de uma planilha',
              () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ImportPage()))),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }
}

/// Livros que entraram só com o ISBN e a busca de dados em andamento.
class PendingBanner extends StatefulWidget {
  const PendingBanner({super.key});
  @override
  State<PendingBanner> createState() => _PendingBannerState();
}

class _PendingBannerState extends State<PendingBanner> {
  bool _busy = false;

  Future<void> _complete(int before) async {
    final messenger = ScaffoldMessenger.of(context);
    final store = context.read<LibraryStore>();
    setState(() => _busy = true);
    await context.read<CatchUp>().run(force: true);
    await store.reload();
    if (!mounted) return;
    setState(() => _busy = false);
    final left = _waiting(store.snap);
    messenger.showSnackBar(SnackBar(
        content: Text(left < before
            ? '${plural(before - left, 'livro completado', 'livros completados')}.'
            : 'Nenhuma fonte respondeu agora. A busca se repete sozinha.')));
  }

  static int _waiting(Snapshot s) => s.books.where((b) => b.metadataStatus == MetadataStatus.pending.name).length;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final n = _waiting(context.watch<LibraryStore>().snap);
    final progress = context.watch<CatchUp>().progress;
    // Uma consulta avulsa não precisa de aviso; uma biblioteca inteira, sim.
    final many = progress != null && progress.total >= 5;
    if (n == 0 && !many) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: SoftCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(many ? 'Buscando capas e dados' : plural(n, 'livro só com o ISBN', 'livros só com o ISBN'),
                  style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 15.5)),
              const SizedBox(height: 3),
              if (many) ...[
                Text('${progress.done} de ${progress.total}', style: TextStyle(color: p.muted, fontSize: 13.5)),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: LinearProgressIndicator(value: progress.done / progress.total, minHeight: 5, borderRadius: BorderRadius.circular(3)),
                ),
              ] else
                Text('Título, autor e capa entram quando uma fonte responder.', style: TextStyle(color: p.muted, fontSize: 13.5, height: 1.3)),
            ]),
          ),
          if (!many)
            _busy || progress != null
                ? const Padding(padding: EdgeInsets.all(14), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))
                : TextButton(onPressed: () => _complete(n), child: const Text('Buscar agora')),
        ]),
      ),
    );
  }
}

/// Convite sazonal: em dezembro para o ano seguinte, em janeiro para o ano corrente.
class GoalPromptCard extends StatelessWidget {
  final int year;
  final DateTime now;
  const GoalPromptCard({super.key, required this.year, required this.now});
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final days = daysBetween(now, DateTime(year));
    final text = days > 1
        ? 'Faltam $days dias para $year. Escolha os livros, veja quantas páginas por dia eles pedem e sele o seu ano.'
        : days == 1
            ? 'Amanhã começa $year. Que tal selar sua meta hoje?'
            : '$year começou! Escolha os livros deste ano e veja quantas páginas por dia eles pedem.';
    return Material(
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      elevation: 3,
      shadowColor: Colors.black38,
      child: InkWell(
        onTap: () => openGoalCeremony(context, year),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [p.primaryDark, p.primary], begin: Alignment.bottomLeft, end: Alignment.topRight),
          ),
          child: Stack(children: [
            Positioned(
              right: -18,
              top: -10,
              child: Text('$year',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(fontSize: 92, fontWeight: FontWeight.w900, color: Colors.white.withValues(alpha: .08), letterSpacing: -4)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.approval, color: GoalColors.gold),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Sua meta de $year', style: context.display(const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700))),
                  ),
                ]),
                const SizedBox(height: 8),
                Text(text, style: const TextStyle(color: Colors.white70, height: 1.35)),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(color: GoalColors.gold, borderRadius: BorderRadius.circular(22)),
                  child: Text(days >= 1 ? 'Planejar $year' : 'Definir meta de $year',
                      style: const TextStyle(color: GoalColors.ink, fontWeight: FontWeight.w800)),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
