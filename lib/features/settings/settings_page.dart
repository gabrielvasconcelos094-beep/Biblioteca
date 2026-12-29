import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/cloth.dart';
import '../../core/language_field.dart';
import '../../core/languages.dart';
import '../../core/prefs.dart';
import '../../core/text.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/book_repository.dart';
import '../../data/library_store.dart';
import '../../domain/home_cards.dart';
import '../classes/manage_classes_page.dart';
import '../add_book/add_book_flow.dart';
import '../../services/lock.dart';
import '../../services/notifications.dart';
import '../goals/goals_page.dart';
import '../notes/review_settings.dart';
import '../organize/author_check_page.dart';
import '../organize/names_page.dart';
import '../organize/roles_page.dart';
import 'data_sources_page.dart';
import 'themes_page.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});
  void _go(BuildContext c, Widget w) => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final name = context.watch<LibraryStore>().readerName;
    Widget tile(IconData i, String t, String sub, Widget page) => ListTile(
          leading: Icon(i, color: p.accent),
          title: Text(t),
          subtitle: Text(sub),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _go(context, page),
        );
    return Scaffold(
      appBar: ClothBar(title: const Text('Configurações')),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 16, 16, bottomGap(context, 16)), children: [
        Card(child: Column(children: [
          ListTile(
            leading: Icon(Icons.badge_outlined, color: p.accent),
            title: const Text('Seu nome'),
            subtitle: Text(name.isEmpty ? 'Para o Início, o perfil e a retrospectiva' : name),
            trailing: const Icon(Icons.edit_outlined, size: 20),
            onTap: () => editReaderName(context),
          ),
          tile(Icons.palette_outlined, 'Aparência', 'Temas, fonte dos títulos, data e hora', const AppearanceSettings()),
          tile(Icons.home_outlined, 'Início', 'Quais cards, em que ordem, e tempo restante', const HomeSettings()),
          tile(Icons.menu_book_outlined, 'Livros e leitor', 'Idioma, autores, fontes de dados, leitor', const BooksSettings()),
          tile(Icons.drive_file_rename_outline, 'Autores e tags', 'Mudar um nome em todos os livros de uma vez', const NamesPage()),
          tile(Icons.category_outlined, 'Classificações', 'Gêneros, movimentos, temas: criar, mudar, desativar', const ManageClassesPage()),
          tile(Icons.flag_outlined, 'Metas', 'Meta diária e anual', const GoalsSettings()),
          tile(Icons.timer_outlined, 'Cronômetro', 'Tela ligada, velocidade de leitura', const TimerSettings()),
          tile(Icons.notifications_outlined, 'Notificações', 'Lembrete diário e devolução', const NotificationSettings()),
          tile(Icons.lock_outline, 'Bloqueio', 'Senha e biometria', const LockSettings()),
          tile(Icons.celebration_outlined, 'Parabéns', 'Mensagens ao concluir livros', const CongratsSettings()),
        ])),
      ]),
    );
  }
}

/// Troca (ou tira) o nome de quem lê.
Future<void> editReaderName(BuildContext context) async {
  final store = context.read<LibraryStore>();
  final v = await askText(context, 'Seu nome', initial: store.readerName, label: 'Nome', optional: true, words: true);
  if (v != null) await store.answerName(v);
}

Widget _page(String title, List<Widget> children) => Builder(
      builder: (context) => Scaffold(
        appBar: ClothBar(title: Text(title)),
        body: ListView(padding: EdgeInsets.fromLTRB(16, 16, 16, bottomGap(context, 16)), children: [Card(child: Column(children: children))]),
      ),
    );

class AppearanceSettings extends StatelessWidget {
  const AppearanceSettings({super.key});
  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final now = DateTime(2026, 3, 9, 18, 30);
    return _page('Aparência', [
      Builder(builder: (context) {
        final pal = paletteById(store.themeId);
        return Semantics(container: true, child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(width: 44, height: 69, child: FittedBox(child: ThemePreview(palette: pal, serif: store.serifTitles))),
          ),
          title: const Text('Temas', style: TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(store.themeFollowSystem
              ? 'Automático: ${paletteById(store.themeId).dark ? kPalettes.first.name : pal.name} de dia, ${paletteById(store.darkThemeId).name} à noite'
              : '${pal.name}, um de ${kPalettes.length} temas claros e escuros'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ThemesPage())),
        ));
      }),
      const Divider(),
      const Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(padding: EdgeInsets.fromLTRB(16, 8, 16, 6), child: Text('Formato de data', style: TextStyle(fontWeight: FontWeight.w800))),
      ),
      RadioGroup<String>(
        groupValue: store.dateFormatPattern,
        onChanged: (v) => store.setDateFormat(v!),
        child: Column(children: [
          for (final f in const ['dd/MM/yyyy', 'MM/dd/yyyy', 'yyyy-MM-dd']) RadioListTile<String>(value: f, title: Text(Fmt(f, true).date(now))),
        ]),
      ),
      SwitchListTile(
        title: const Text('Relógio de 24 horas'),
        subtitle: Text(Fmt(store.dateFormatPattern, store.time24h).time(now)),
        value: store.time24h,
        onChanged: store.setTime24h,
      ),
    ]);
  }
}

/// O que aparece no Início, e em que ordem.
class HomeSettings extends StatefulWidget {
  const HomeSettings({super.key});
  @override
  State<HomeSettings> createState() => _HomeSettingsState();
}

class _HomeSettingsState extends State<HomeSettings> {
  /// Em que lugar cada card foi solto: a gravação chega um instante depois.
  List<String>? _order;

  Future<void> _set(List<String>? order) async {
    setState(() => _order = order ?? homeOrder(null));
    await context.read<LibraryStore>().setHomeCardOrder(order);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final p = context.pal;
    final hidden = store.hiddenHomeCards;
    final order = _order ?? store.homeCardOrder;
    final moved = order.join(',') != kHomeCards.keys.join(',');
    return Scaffold(
      appBar: ClothBar(title: const Text('Início')),
      body: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Text('Arraste pelo puxador para mudar a ordem. Desligue o que não quiser ver.', style: TextStyle(color: p.muted, height: 1.4)),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: DecoratedSliver(
            decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(18)),
            sliver: SliverReorderableList(
              itemCount: order.length,
              onReorderStart: (_) => HapticFeedback.selectionClick(),
              onReorder: (from, to) => _set([...order]..removeAt(from)..insert(to > from ? to - 1 : to, order[from])),
              proxyDecorator: (child, _, _) => Material(color: p.card, elevation: 6, borderRadius: BorderRadius.circular(14), child: child),
              itemBuilder: (_, i) {
                final id = order[i], on = !hidden.contains(id);
                return Material(
                  key: ValueKey(id),
                  type: MaterialType.transparency,
                  child: Row(children: [
                    ReorderableDragStartListener(
                      index: i,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 8, 16),
                        child: Icon(Icons.drag_handle, color: p.muted, semanticLabel: 'Arrastar ${kHomeCards[id]}'),
                      ),
                    ),
                    Expanded(
                      child: SwitchListTile(
                        contentPadding: const EdgeInsets.only(left: 4, right: 16),
                        title: Text(kHomeCards[id]!, style: TextStyle(color: on ? p.text : p.muted)),
                        value: on,
                        onChanged: (v) => store.setHiddenHomeCards(v ? (hidden..remove(id)) : (hidden..add(id))),
                      ),
                    ),
                  ]),
                );
              },
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, bottomGap(context)),
          sliver: SliverToBoxAdapter(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (moved)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: TextButton.icon(onPressed: () => _set(null), icon: const Icon(Icons.restart_alt, size: 19), label: const Text('Voltar à ordem original')),
                  ),
                ),
              SizedBox(height: moved ? 6 : 16),
              Card(
                margin: EdgeInsets.zero,
                child: SwitchListTile(
                  title: const Text('Mostrar tempo restante de leitura'),
                  subtitle: const Text('Estimativa a partir das páginas que faltam e da sua velocidade'),
                  value: store.showRemainingTime,
                  onChanged: store.setShowRemainingTime,
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class BooksSettings extends StatelessWidget {
  const BooksSettings({super.key});
  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    return _page('Livros e leitor', [
      ListTile(
        title: const Text('Idioma padrão no cadastro'),
        subtitle: Text(store.defaultLanguage.isEmpty ? 'Automático (pelo ISBN)' : languageLabel(store.defaultLanguage)),
        trailing: const Icon(Icons.chevron_right),
        onTap: () async {
          final r = await pickLanguage(context,
              current: store.defaultLanguage.isEmpty ? null : store.defaultLanguage,
              title: 'Idioma padrão no cadastro',
              none: 'Automático (pelo ISBN)');
          if (r != null) await store.setDefaultLanguage(r.$1 ?? '');
        },
      ),
      SwitchListTile(
        title: const Text('Autores como “Sobrenome, Nome”'),
        value: store.authorLastFirst,
        onChanged: store.setAuthorLastFirst,
      ),
      const _MissingCoversTile(),
      ListTile(
        title: const Text('Conferir autores'),
        subtitle: Text(authorsSummary(store) ?? 'Compara os autores da biblioteca com as fontes'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => openAuthorCheck(context),
      ),
      ListTile(
        title: const Text('Separar quem traduziu'),
        subtitle: Text(switch (uncheckedAuthors(store).length) {
          0 => 'Nenhum livro novo com mais de um autor',
          final n => '${plural(n, 'livro tem', 'livros têm')} mais de um nome como autor',
        }),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => openRoles(context),
      ),
      ListTile(
        title: const Text('Fontes de dados'),
        subtitle: Text(switch (context.read<AddBookFlow?>()?.google) {
          null => 'De onde vêm título, autor e capa',
          final g when g.refusal != null => 'A chave do Google Books não está valendo',
          final g when (g.currentKey ?? '').isEmpty => 'Falta a chave do Google Books, que é de graça',
          _ => 'De onde vêm título, autor e capa; Google Books com chave',
        }),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const DataSourcesPage())),
      ),
      const Divider(),
      SwitchListTile(
        title: const Text('Vibrar ao ler um código'),
        subtitle: const Text('Confirmação tátil quando o ISBN é reconhecido'),
        value: store.scannerHaptic,
        onChanged: store.setScannerHaptic,
      ),
      SwitchListTile(
        title: const Text('Bipe ao ler um código'),
        subtitle: const Text('No modo silencioso do aparelho ele não toca'),
        value: store.scannerSound,
        onChanged: store.setScannerSound,
      ),
    ]);
  }
}

class GoalsSettings extends StatelessWidget {
  const GoalsSettings({super.key});
  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    return _page('Metas', [
      ListTile(
        title: const Text('Meta diária de leitura'),
        subtitle: Text(store.dailyGoalMinutes == 0 ? 'Sem meta' : '${store.dailyGoalMinutes} minutos por dia'),
        trailing: const Icon(Icons.edit),
        onTap: () async {
          final v = await askNumber(context, 'Minutos por dia (0 = sem meta)', initial: store.dailyGoalMinutes, suffix: 'min');
          if (v != null) await store.setDailyGoalMinutes(v);
        },
      ),
      Builder(builder: (_) {
        final y = DateTime.now().year;
        final g = store.yearGoal(y);
        return ListTile(
          title: const Text('Metas anuais'),
          subtitle: Text(g == null ? 'Sem meta para $y' : 'Meta de $y: ${plural(g.books, 'livro', 'livros')}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const GoalsPage())),
        );
      }),
    ]);
  }
}

class TimerSettings extends StatelessWidget {
  const TimerSettings({super.key});
  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    return _page('Cronômetro', [
      SwitchListTile(
        title: const Text('Manter a tela ligada'),
        subtitle: const Text('Enquanto o cronômetro estiver rodando'),
        value: store.keepScreenOnTimer,
        onChanged: store.setKeepScreenOnTimer,
      ),
      ListTile(
        title: const Text('Velocidade de leitura'),
        subtitle: Text('${store.pagesPerHour} páginas por hora. Vale enquanto o cronômetro não tiver medido a sua; a maioria dos adultos lê de 40 a 55.'),
        trailing: const Icon(Icons.edit),
        onTap: () async {
          final v = await askNumber(context, 'Páginas por hora', initial: store.pagesPerHour);
          if (v != null && v > 0) await store.setPagesPerHour(v);
        },
      ),
    ]);
  }
}

class NotificationSettings extends StatefulWidget {
  const NotificationSettings({super.key});
  @override
  State<NotificationSettings> createState() => _NotificationSettingsState();
}

class _NotificationSettingsState extends State<NotificationSettings> {
  /// Os avisos saem no minuto? `null` enquanto o Android não respondeu.
  bool? _exact;

  @override
  void initState() {
    super.initState();
    _check(context.read<NotificationService>().exactAllowed());
  }

  Future<void> _check(Future<bool> asked) async {
    try {
      final v = await asked;
      if (mounted) setState(() => _exact = v);
    } on Object {
      // sem resposta, a linha da permissão não aparece
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final svc = context.read<NotificationService>();
    final m = store.reminderMinutes;
    final label = '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
    Future<bool> allowed() async {
      if (await svc.requestPermission()) return true;
      if (context.mounted) toast(context, 'Permita as notificações nas configurações do Android.');
      return false;
    }

    Future<void> apply(Future<void> Function() save) async {
      await save();
      await store.reload();
      await svc.sync(store);
    }

    final on = store.reminderEnabled;
    return _page('Notificações', [
      SwitchListTile(
        title: const Text('Lembrete de leitura'),
        subtitle: Text(store.reminderSkipsRead ? 'Às $label, nos dias ainda sem leitura' : 'Todos os dias às $label'),
        value: on,
        onChanged: (v) async {
          if (v && !await allowed()) return;
          await apply(() => store.setReminder(v, m));
        },
      ),
      ListTile(
        enabled: on,
        title: const Text('Horário do lembrete'),
        subtitle: Text(label),
        trailing: const Icon(Icons.access_time),
        onTap: () async {
          final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60));
          if (t != null) await apply(() => store.setReminder(true, t.hour * 60 + t.minute));
        },
      ),
      SwitchListTile(
        title: const Text('Pular os dias com leitura'),
        subtitle: const Text('Se você já leu no dia, o lembrete não aparece'),
        value: store.reminderSkipsRead,
        onChanged: on ? (v) => apply(() => store.setReminderSkipsRead(v)) : null,
      ),
      SwitchListTile(
        title: const Text('Aviso de devolução'),
        subtitle: const Text('Na véspera do prazo dos livros emprestados ou alugados, às 9h'),
        value: store.returnNoticeEnabled,
        onChanged: (v) async {
          if (v && !await allowed()) return;
          await apply(() => store.setReturnNotice(v));
        },
      ),
      ListTile(
        title: const Text('Revisão das notas'),
        subtitle: Text(store.reviewReminderEnabled ? 'Aviso ligado' : 'Aviso desligado'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ReviewSettingsPage())),
      ),
      if (_exact == false)
        ListTile(
          title: const Text('Avisos na hora exata'),
          subtitle: const Text('Sem esta permissão, o Android pode atrasar os avisos'),
          trailing: TextButton(
            onPressed: () async {
              await _check(svc.askExact());
              await svc.sync(store);
            },
            child: const Text('Permitir'),
          ),
        ),
    ]);
  }
}

class LockSettings extends StatefulWidget {
  const LockSettings({super.key});
  @override
  State<LockSettings> createState() => _LockSettingsState();
}

class _LockSettingsState extends State<LockSettings> {
  static const _graces = {0: 'Na hora', 15: 'Depois de 15 segundos', 60: 'Depois de 1 minuto', 300: 'Depois de 5 minutos'};
  bool? _bioAvailable;

  @override
  void initState() {
    super.initState();
    LockService(context.read<LibraryStore>()).biometricAvailable().then((v) {
      if (mounted) setState(() => _bioAvailable = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final lock = LockService(store);
    Future<bool> confirm() async => await showDialog<String>(context: context, builder: (_) => PinDialog(verify: lock.verify)) != null;
    Future<String?> choose() => showDialog<String>(context: context, builder: (_) => const PinDialog());
    return _page('Bloqueio', [
      SwitchListTile(
        title: const Text('Proteger com senha'),
        subtitle: const Text('Pede a senha ao abrir o app e ao voltar para ele'),
        value: store.lockEnabled,
        onChanged: (on) async {
          if (!on) {
            if (await confirm()) await lock.disable();
          } else if (await choose() case final pin?) {
            await lock.setPin(pin);
          }
        },
      ),
      if (store.lockEnabled) ...[
        ListTile(
          title: const Text('Ao voltar, pedir a senha'),
          subtitle: Text(_graces[store.lockGrace] ?? 'Depois de ${store.lockGrace} segundos'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () async {
            final pick = await showDialog<int>(
              context: context,
              builder: (ctx) => SimpleDialog(title: const Text('Ao voltar, pedir a senha'), children: [
                RadioGroup<int>(
                  groupValue: store.lockGrace,
                  onChanged: (v) => Navigator.of(ctx).pop(v),
                  child: Column(children: [
                    for (final e in _graces.entries) RadioListTile<int>(value: e.key, title: Text(e.value)),
                  ]),
                ),
              ]),
            );
            if (pick != null) await store.putSetting('lock_grace', '$pick');
          },
        ),
        ListTile(
          title: const Text('Alterar senha'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () async {
            final messenger = ScaffoldMessenger.of(context);
            if (!await confirm()) return;
            final pin = await choose();
            if (pin == null) return;
            await lock.setPin(pin);
            messenger.showSnackBar(const SnackBar(content: Text('Senha alterada.')));
          },
        ),
        SwitchListTile(
          title: const Text('Usar biometria'),
          subtitle: Text(_bioAvailable == false ? 'Indisponível neste aparelho' : 'Digital ou rosto, conforme o aparelho'),
          value: store.lockBiometric,
          onChanged: _bioAvailable == true
              ? (v) async {
                  if (v && !await lock.biometricAuth()) return;
                  await lock.setBiometric(v);
                }
              : null,
        ),
      ],
      const Padding(
        padding: EdgeInsets.all(16),
        child: Text('Não há como recuperar uma senha esquecida: nesse caso, reinstale o app e volte a uma cópia de segurança. A senha não vai na cópia.', style: TextStyle(fontSize: 13, height: 1.35)),
      ),
    ]);
  }
}

/// Pede a senha atual ([verify]) ou uma nova, digitada duas vezes. Os erros
/// aparecem aqui mesmo, sem fechar.
class PinDialog extends StatefulWidget {
  final bool Function(String pin)? verify;
  const PinDialog({super.key, this.verify});
  @override
  State<PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<PinDialog> {
  final _pin = TextEditingController(), _again = TextEditingController();
  final _second = FocusNode();
  String? _error;

  bool get _isNew => widget.verify == null;
  bool get _ready => _pin.text.length >= 4 && (!_isNew || _again.text.length >= 4);

  @override
  void dispose() {
    _pin.dispose();
    _again.dispose();
    _second.dispose();
    super.dispose();
  }

  void _done() {
    if (!_ready) return;
    final wrong = _isNew ? (_pin.text == _again.text ? null : 'As duas não são iguais') : (widget.verify!(_pin.text) ? null : 'Senha incorreta');
    if (wrong == null) return Navigator.pop(context, _pin.text);
    setState(() {
      _error = wrong;
      (_isNew ? _again : _pin).clear();
    });
  }

  Widget _field(TextEditingController c, String label, {FocusNode? focus, String? help, bool last = false}) => TextField(
    controller: c,
    focusNode: focus,
    autofocus: focus == null,
    obscureText: true,
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    maxLength: 8,
    textInputAction: last ? TextInputAction.done : TextInputAction.next,
    onChanged: (_) => setState(() => _error = null),
    onSubmitted: (_) => last ? _done() : _second.requestFocus(),
    decoration: InputDecoration(labelText: label, helperText: help, errorText: last ? _error : null, counterText: ''),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_isNew ? 'Nova senha' : 'Senha atual'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _field(_pin, _isNew ? 'Senha' : 'Digite a senha', help: _isNew ? 'De 4 a 8 números' : null, last: !_isNew),
        if (_isNew) ...[const SizedBox(height: 12), _field(_again, 'A mesma senha, de novo', focus: _second, last: true)],
      ],
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
      FilledButton(onPressed: _ready ? _done : null, child: Text(_isNew ? 'Salvar a senha' : 'Continuar')),
    ],
  );
}

class CongratsSettings extends StatelessWidget {
  const CongratsSettings({super.key});
  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    return _page('Parabéns', [
      SwitchListTile(
        title: const Text('Parabenizar ao concluir um livro'),
        value: store.congrats,
        onChanged: store.setCongrats,
      ),
    ]);
  }
}

/// "Buscar capas que faltam": percorre os livros com ISBN e sem capa (exceto
/// os que o usuário deixou sem capa de propósito) e tenta todas as fontes.
class _MissingCoversTile extends StatelessWidget {
  const _MissingCoversTile();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final missing = store.snap.books
        .where((b) => b.isbn13 != null && b.coverFile == null && !BookRepository.coverEditedByUser(b))
        .length;
    return ListTile(
      title: const Text('Buscar capas que faltam'),
      subtitle: Text(missing == 0
          ? 'Todos os livros com ISBN já têm capa'
          : '$missing ${missing == 1 ? 'livro com ISBN está' : 'livros com ISBN estão'} sem capa'),
      trailing: const Icon(Icons.image_search_outlined),
      enabled: missing > 0,
      onTap: () => _run(context),
    );
  }

  Future<void> _run(BuildContext context) async {
    final flow = context.read<AddBookFlow>();
    final progress = ValueNotifier<(int, int)>((0, 0));
    var closed = false;
    unawaited(showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Buscando capas'),
        content: ValueListenableBuilder<(int, int)>(
          valueListenable: progress,
          builder: (_, v, _) => Column(mainAxisSize: MainAxisSize.min, children: [
            LinearProgressIndicator(value: v.$2 == 0 ? null : v.$1 / v.$2),
            const SizedBox(height: 12),
            Text(v.$2 == 0 ? 'Preparando…' : '${v.$1} de ${v.$2}'),
          ]),
        ),
      ),
    ).then((_) => closed = true));
    final found = await flow.findMissingCovers(onProgress: (d, t) => progress.value = (d, t));
    if (!context.mounted) return;
    if (!closed) Navigator.of(context, rootNavigator: true).pop();
    toast(context, found == 0 ? 'Nenhuma capa nova encontrada.' : '$found ${found == 1 ? 'capa encontrada' : 'capas encontradas'}.');
  }
}
