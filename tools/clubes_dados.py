#!/usr/bin/env python3
"""Junta clubes_edicoes.txt e clubes_obras.txt em packages/book_lookup/lib/src/club_facts.dart.

    python3 tools/clubes_dados.py

Uma linha por livro, na ordem de club_table.dart. Não usa a internet: rode depois de mudar
um dos dois arquivos, ou depois de clubes.py."""
import os, re

AQUI = os.path.dirname(os.path.abspath(__file__))
LIB = os.path.join(AQUI, '..', 'packages/book_lookup/lib/src')


def tabela():
    """Os livros de club_table.dart: (grupo, título, autor, o resto da linha)."""
    s = open(os.path.join(LIB, 'club_table.dart')).read()
    txt = r"'((?:[^'\\]|\\.)*)'"
    limpa = lambda t: re.sub(r'\\(.)', r'\1', t)
    clube, tag = s.split('const tagTable')
    for foto, t, a, isbn, q in re.findall(rf'^  \({txt}, {txt}, {txt}, {txt}, {txt}\)', clube, re.M):
        yield dict(grupo='Clube', titulo=limpa(t), autor=limpa(a), foto=foto, finais=isbn.split(), cantos=q)
    for t, a, u, ano in re.findall(rf'^  \({txt}, {txt}, {txt}, (\d+)\)', tag, re.M):
        yield dict(grupo='TAG', titulo=limpa(t), autor=limpa(a), url=u, ano=int(ano))


def le(nome, colunas):
    """{(grupo, título[, autor]): campos}."""
    out, grupo = {}, None
    for l in open(os.path.join(AQUI, nome)):
        l = l.rstrip('\n')
        if not l or l.startswith('#'):
            continue
        if l.startswith('['):
            grupo = l.strip('[]')
            continue
        t, *v = [c.strip() for c in l.split('|')]
        nomes = colunas(grupo)
        assert len(v) == len(nomes), l
        assert (grupo, t) not in out, l
        out[grupo, t] = dict(zip(nomes, v))
    return out


# O idioma original do Clube está no catálogo dele; aqui, o que não é o do país.
PAIS = {'GB': 'en', 'US': 'en', 'IE': 'en', 'BR': 'pt', 'PT': 'pt', 'FR': 'fr', 'RU': 'ru', 'IT': 'it', 'DE': 'de', 'ES': 'es', 'AR': 'es', 'JP': 'ja', 'GR': 'grc', 'IS': 'is'}
FORA = {'Fábulas': 'grc', 'Obras Completas (Virgílio)': 'la', 'O Processo': 'de'}


def fatos():
    """Cada livro da tabela com tudo o que se sabe dele."""
    ed = le('clubes_edicoes.txt', lambda g: ['edicao', 'ano', 'paginas', 'isbn', 'traducao'])
    ob = le('clubes_obras.txt', lambda g: ['pais', 'ano_obra', 'sinopse' if g == 'Clube' else 'idioma_original'])
    out = []
    for b in tabela():
        # Dois livros do Clube se chamam "Obras Completas": o arquivo diz o autor entre parênteses.
        k = next(k for k in ed if k[0] == b['grupo'] and (k[1] == b['titulo'] or k[1] == f"{b['titulo']} ({b['autor'].split()[-1]})"))
        x = {**b, **ed.pop(k), **ob.pop(k)}
        x['aprox'] = x['paginas'].endswith('~')
        for c in ('ano', 'paginas', 'ano_obra'):
            x[c] = int(x[c].strip('~')) if x[c] else None
        x['traducao'] = [t.strip() for t in x['traducao'].split(';') if t.strip()]
        if b['grupo'] == 'Clube':
            x['idioma_original'] = FORA.get(k[1]) or PAIS[x['pais']]
            x['isbn'] = x['isbn'] or ('9786587036' + b['finais'][0] if len(b['finais']) == 1 else '')
        x['isbn'], *x['outros_isbn'] = x['isbn'].split() or ['']
        out.append(x)
    assert not ed and not ob, (list(ed), list(ob))
    return out


def main():
    s = lambda t: "'" + (t or '').replace('\\', r'\\').replace("'", r"\'").replace('$', r'\$') + "'"
    n = lambda v: 'null' if v is None else str(v)
    livros = fatos()
    with open(os.path.join(LIB, 'club_facts.dart'), 'w') as f:
        f.write('// Feito por tools/clubes_dados.py; não edite à mão.\n// ignore_for_file: lines_longer_than_80_chars\n\n'
                '/// O que se sabe de cada livro dos clubes, na ordem de `clubeTable` e depois `tagTable`:\n'
                '/// edição, ano dela, páginas, ISBN (e outros da mesma edição), tradução (separada por ";"), idioma original, país e\n'
                '/// ano da obra, e a sinopse (só nos do Clube, escrita para o Biblio).\n'
                'const clubFacts = <(String, int?, int?, String, String, String, String, int?, String)>[\n')
        for x in livros:
            f.write(f"  ({s(x['edicao'])}, {n(x['ano'])}, {n(x['paginas'])}, {s(' '.join([x['isbn'], *x['outros_isbn']]))}, {s(';'.join(x['traducao']))}, "
                    f"{s(x['idioma_original'])}, {s(x['pais'])}, {n(x['ano_obra'])}, {s(x.get('sinopse'))}),\n")
        f.write('];\n')
    conta = lambda c: sum(bool(x.get(c)) for x in livros)
    print(len(livros), 'livros;', {c: conta(c) for c in ('edicao', 'ano', 'paginas', 'isbn', 'traducao', 'idioma_original', 'pais', 'ano_obra', 'sinopse')})


if __name__ == '__main__':
    main()
