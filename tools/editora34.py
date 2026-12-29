#!/usr/bin/env python3
"""Refaz packages/book_lookup/lib/src/house_table.dart com a lista geral que a Editora
34 publica para livrarias (editora34.com.br/livrarias-distribuidores).

    python3 -I tools/editora34.py lista.xlsx
"""
import html
import re
import sys
import unicodedata
import zipfile
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / 'packages/book_lookup/lib/src/house_table.dart'
OWN = ('978857326', '978655525', '9788585490', '9788569841')
ARTICLE = re.compile(r'^(.*), (O|A|Os|As|Um|Uma|La|El|Le)( \(.*\)| - .*|:.*)?$')


def rows(path):
    z = zipfile.ZipFile(path)
    text = lambda x: html.unescape(''.join(re.findall(r'<t[^>]*>(.*?)</t>', x, re.S)))
    shared = [text(x) for x in re.findall(r'<si>(.*?)</si>', z.read('xl/sharedStrings.xml').decode(), re.S)]
    for r in re.findall(r'<row[^>]*>(.*?)</row>', z.read('xl/worksheets/sheet1.xml').decode(), re.S):
        c = {}
        for a, b in re.findall(r'<c ([^>]*?)(?:/>|>(.*?)</c>)', r, re.S):
            v = re.search(r'<v>(.*?)</v>', b or '')
            if v:
                c[re.search(r'r="([A-Z]+)', a)[1]] = shared[int(v[1])] if 't="s"' in a else v[1]
        yield c


def title(t):
    t = re.sub(r'\s+', ' ', t).strip()
    if m := ARTICLE.match(t):
        t = f'{m[2]} {m[1]}{m[3] or ""}'
    return t[0].upper() + t[1:]


def authors(a):
    """Só quem escreveu: organizador não é autor."""
    out = []
    for n in re.split(r'\s*(?:;|/| e (?=[^,]+,)| & )\s*', re.sub(r'\s+', ' ', a or '').strip()):
        if not n or re.search(r'\((?:orgs?|coord|ed)s?\.?\)|v[áa]rios|diversos', n, re.I):
            continue
        n = re.sub(r'\s*\(.*?\)', '', n)
        last, _, first = n.partition(', ')
        out.append(f'{first} {last}'.replace(',', ' ').strip())
    return '; '.join(out)


def main():
    lines, seen = [], set()
    for c in rows(sys.argv[1]):
        isbn = re.sub(r'\D', '', c.get('A', ''))
        # A lista também traz livros de editoras que ela só distribui.
        if not isbn.startswith(OWN) or len(isbn) != 13 or not c.get('B') or isbn in seen:
            continue
        seen.add(isbn)
        q = lambda s: "'" + unicodedata.normalize('NFC', s).replace('\\', '').replace("'", "\\'").replace('$', '\\$') + "'"
        pages = int(float(c['G'])) if re.fullmatch(r'\d+(\.\d+)?', c.get('G', '')) else 0
        lines.append(f"  ({q(isbn)}, {q(title(c['B']))}, {q(authors(c.get('C')))}, {pages}),")
    OUT.write_text('''// Feito por tools/editora34.py; não edite à mão.
// ignore_for_file: lines_longer_than_80_chars

/// Os livros em catálogo da Editora 34: ISBN, título, autores e páginas (0 = não diz).
/// O Google tem quase todas estas fichas, mas não as mostra na busca por título.
const editora34 = <(String, String, String, int)>[
''' + '\n'.join(lines) + '\n];\n')
    print(len(lines), 'livros')


main()
