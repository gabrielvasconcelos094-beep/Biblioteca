import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/library_store.dart';
import '../domain/origins.dart';
import 'countries.dart';
import 'text.dart';
import 'theme.dart';
import 'widgets.dart';

/// A bandeira do país, de largura [size]; o nome vem sempre ao lado.
class Flag extends StatelessWidget {
  final String code;
  final double size;
  const Flag(this.code, {super.key, this.size = 28});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: size,
          height: size * .75,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(size * .11)),
          // o fio separa do fundo as bandeiras brancas
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(size * .11),
            border: Border.all(color: const Color(0x29000000), width: .8),
          ),
          child: Image.asset('assets/flags/${code.toLowerCase()}.webp',
              fit: BoxFit.cover, filterQuality: FilterQuality.medium, gaplessPlayback: true, errorBuilder: (_, _, _) => const SizedBox()),
        ),
      );
}

/// Escolhe um país: os que a biblioteca já usa vêm primeiro. Devolve `(null,)`
/// para "Não informado" e `null` se a pessoa desistiu.
Future<(String?,)?> pickCountry(BuildContext context, {String? current}) => showSheet<(String?,)>(
      context: context,
      showDragHandle: true,
      builder: (_) => _CountrySheet(current: current),
    );

class _CountrySheet extends StatefulWidget {
  final String? current;
  const _CountrySheet({required this.current});
  @override
  State<_CountrySheet> createState() => _CountrySheetState();
}

class _CountrySheetState extends State<_CountrySheet> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final n = <String, int>{};
    for (final b in context.read<LibraryStore>().snap.books) {
      if (b.originCountry case final c?) n[c] = (n[c] ?? 0) + 1;
    }
    final q = fold(_q.text.trim());
    int byName(String a, String b) => fold(countryName(a)).compareTo(fold(countryName(b)));
    final used = [for (final c in n.keys) if (countryMatches(c, q)) c]..sort((a, b) => n[a] != n[b] ? n[b]!.compareTo(n[a]!) : byName(a, b));
    final rest = [for (final c in kCountryNames.keys) if (!n.containsKey(c) && countryMatches(c, q)) c]..sort(byName);
    Widget head(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
          child: Text(t, style: TextStyle(color: p.muted, fontWeight: FontWeight.w600, fontSize: 13.5)),
        );
    Widget option(String? c) => ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          visualDensity: VisualDensity.compact,
          leading: c == null ? null : Flag(c),
          title: Text(c == null ? 'Não informado' : countryName(c)),
          subtitle: c != null && c == widget.current ? Text(continentOf(c) ?? '') : null,
          trailing: c == widget.current ? Icon(Icons.check, color: p.accent) : null,
          selected: c == widget.current,
          onTap: () => Navigator.pop(context, (c,)),
        );
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .82,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Text('Onde o livro foi escrito?',
                style: context.display(TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: p.text))),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              textAlignVertical: TextAlignVertical.center,
              controller: _q,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) {
                final l = [...used, ...rest];
                if (q.isNotEmpty && l.isNotEmpty) Navigator.pop(context, (l.first,));
              },
              decoration: const InputDecoration(hintText: 'Procurar país', prefixIcon: Icon(Icons.search)),
            ),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.only(bottom: 20), children: [
              if (q.isEmpty) option(null),
              if (used.isNotEmpty) head('Na sua biblioteca'),
              for (final c in used) option(c),
              if (rest.isNotEmpty && used.isNotEmpty) head('Outros'),
              for (final c in rest) option(c),
              if (used.isEmpty && rest.isEmpty)
                Padding(padding: const EdgeInsets.all(20), child: Text('Nenhum país com esse nome.', style: TextStyle(color: p.muted))),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// País e ano da obra, à medida que são preenchidos.
class OriginChoice {
  String? country;

  /// Negativo = antes de Cristo.
  int? year;
  OriginChoice([this.country, this.year]);
}

/// "Onde foi escrito" e "em que ano": opcionais e sempre à mão. O país de outro
/// livro da mesma pessoa aparece como sugestão, para aceitar com um toque.
class OriginFields extends StatefulWidget {
  final OriginChoice choice;

  /// Autores do livro neste momento, para a sugestão.
  final List<String> authors;
  final int? bookId;
  final VoidCallback? onChanged;

  /// Vários livros em sequência: o foco do ano e para onde ir ao terminá-lo.
  final FocusNode? yearFocus;
  final VoidCallback? onYearDone;
  const OriginFields({super.key, required this.choice, this.authors = const [], this.bookId, this.onChanged, this.yearFocus, this.onYearDone});
  @override
  State<OriginFields> createState() => _OriginFieldsState();
}

class _OriginFieldsState extends State<OriginFields> {
  late bool _bc = (widget.choice.year ?? 0) < 0;
  late final _year = TextEditingController(text: widget.choice.year == null ? '' : '${widget.choice.year!.abs()}');

  @override
  void dispose() {
    _year.dispose();
    super.dispose();
  }

  /// Em tela estreita, o rótulo encolhe um pouco em vez de perder o fim.
  static Widget _label(String t) => FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(t, maxLines: 1));

  static const _suffix = BoxConstraints(minWidth: 48, minHeight: 48, maxHeight: 48);

  bool get _future => !_bc && (int.tryParse(_year.text) ?? 0) > DateTime.now().year;

  void _set(VoidCallback change) {
    setState(change);
    final n = int.tryParse(_year.text);
    widget.choice.year = n == null || n == 0 || _future ? null : (_bc ? -n : n);
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = widget.choice;
    final like = c.country == null ? countryLike(context.watch<LibraryStore>().snap, widget.authors, except: widget.bookId) : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          flex: 11,
          child: Semantics(
            button: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () async {
                FocusScope.of(context).unfocus();
                final r = await pickCountry(context, current: c.country);
                if (r != null && mounted) _set(() => c.country = r.$1);
              },
              child: InputDecorator(
                isEmpty: c.country == null,
                decoration: InputDecoration(label: _label('País de origem'), suffixIcon: const SizedBox(width: 48, height: 48, child: Icon(Icons.expand_more)), suffixIconConstraints: _suffix, helperText: continentOf(c.country)),
                // Vazio também ocupa a linha: os dois campos têm a mesma altura.
                child: Text(c.country == null ? '' : countryName(c.country!), maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyLarge),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 9,
          child: TextField(
            controller: _year,
            focusNode: widget.yearFocus,
            textInputAction: widget.onYearDone == null ? null : TextInputAction.next,
            onEditingComplete: widget.onYearDone,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
            onChanged: (_) => _set(() {}),
            decoration: InputDecoration(
              label: _label('Escrito em'),
              hintText: 'Ano',
              errorText: _future ? 'Ano que ainda não chegou' : null,
              errorMaxLines: 2,
              suffixIconConstraints: _suffix,
              // Botão e dica são uma coisa só para o leitor de tela.
              suffixIcon: MergeSemantics(
                child: Tooltip(
                  message: 'Antes ou depois de Cristo',
                  child: TextButton(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(48, 48), tapTargetSize: MaterialTapTargetSize.shrinkWrap, visualDensity: VisualDensity.standard),
                    onPressed: () => _set(() => _bc = !_bc),
                    child: Text(_bc ? 'a.C.' : 'd.C.', style: TextStyle(color: _bc ? p.accent : p.muted, fontWeight: _bc ? FontWeight.w700 : null)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
      if (like != null)
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: ActionChip(
              avatar: Flag(like.country, size: 20),
              label: Text('${countryName(like.country)}, como outro livro de ${like.author}', overflow: TextOverflow.ellipsis),
              onPressed: () => _set(() => c.country = like.country),
            ),
          ),
        ),
    ]);
  }
}
