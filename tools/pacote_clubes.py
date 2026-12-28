#!/usr/bin/env python3
"""Faz o pacote com os livros do Clube de Literatura Clássica e da TAG, para importar no Biblio.

    pip install pillow numpy
    python3 tools/pacote_clubes.py --pasta /tmp/clubes --saida /tmp/Livros-dos-clubes.zip

Usa a tabela que o app traz (club_table.dart, feita por clubes.py) e o registro brasileiro
de ISBN. As capas são dos clubes: o arquivo é para uso de quem tem os livros, e não entra
no repositório.
"""
import argparse, io, json, os, re, subprocess, unicodedata, zipfile
from concurrent.futures import ThreadPoolExecutor

from PIL import Image

from clubes import CLUBE, baixa, endireita

RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
EDITORA = {'Clube': 'Clube de Literatura Clássica', 'TAG': 'TAG - Experiências Literárias'}
ALTURA = 480


def tabela():
    s = open(os.path.join(RAIZ, 'packages/book_lookup/lib/src/club_table.dart')).read()
    txt = r"'((?:[^'\\]|\\.)*)'"
    limpa = lambda t: re.sub(r'\\(.)', r'\1', t)
    clube, tag = s.split('const tagTable')
    for foto, t, a, isbn, q in re.findall(rf'^  \({txt}, {txt}, {txt}, {txt}, {txt}\)', clube, re.M):
        n = [int(v) / 1000 for v in q.split(',')]
        yield dict(grupo='Clube', titulo=limpa(t), autor=limpa(a), foto=foto, isbn='9786587036' + isbn if len(isbn) == 3 else None, cantos=list(zip(n[::2], n[1::2])))
    for t, a, u, ano in re.findall(rf'^  \({txt}, {txt}, {txt}, (\d+)\)', tag, re.M):
        yield dict(grupo='TAG', titulo=limpa(t), autor=limpa(a), url=u, ano=int(ano), isbn=None)


def codigo(p):
    return p + str((10 - sum(int(c) * (3 if i % 2 else 1) for i, c in enumerate(p)) % 10) % 10)


def registro(isbn):
    try:
        d = json.loads(baixa(f'https://brasilapi.com.br/api/isbn/v1/{isbn}?providers=cbl'))
        return isbn, d if d.get('title') else None
    except ValueError:
        return isbn, None


def chave(t):
    t = unicodedata.normalize('NFD', t.lower())
    return ' '.join(w for w in re.findall(r'[a-z0-9]+', ''.join(c for c in t if unicodedata.category(c) != 'Mn')) if w not in {'o', 'a', 'os', 'as', 'e'})


def guarda(f, url):
    if os.path.exists(f):
        return True
    dados = baixa(url)
    if dados:
        open(f, 'wb').write(dados)
    return bool(dados)


def capa(b, pasta):
    """A capa em JPEG; None se o endereço não responde daqui (o app a busca depois)."""
    if b['grupo'] == 'Clube':
        f = os.path.join(pasta, b['foto'] + '.webp')
        if not guarda(f, f"{CLUBE}/images/catalogo/{b['foto']}.webp"):
            return None
        im = endireita(f, b['cantos'], ALTURA * 2 // 3, ALTURA)
    else:
        f = os.path.join(pasta, 'tag-' + re.sub(r'\W', '_', b['url'])[-90:])
        if not guarda(f, b['url']):
            return None
        im = Image.open(f).convert('RGB')
        im = im.resize((round(im.width * ALTURA / im.height), ALTURA), Image.LANCZOS)
    out = io.BytesIO()
    im.save(out, 'JPEG', quality=84, optimize=True)
    return out.getvalue()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--pasta', required=True)
    ap.add_argument('--saida', required=True)
    o = ap.parse_args()
    os.makedirs(o.pasta, exist_ok=True)
    livros = list(tabela())
    with ThreadPoolExecutor(8) as p:
        fichas = {i: d for i, d in p.map(registro, [codigo(f'{x}{n:02}') for x in ('9786587036', '9786588526') for n in range(100)]) if d}
        capas = list(p.map(lambda b: capa(b, o.pasta), livros))
    # A caixinha da TAG só tem o ISBN dela quando a própria TAG edita o livro. O mesmo
    # título em dois códigos não diz qual é o do exemplar.
    da_tag = {}
    for i, d in fichas.items():
        if i.startswith('9786588526'):
            da_tag.setdefault(chave(d['title']), []).append(i)
    saida = []
    with zipfile.ZipFile(o.saida, 'w', zipfile.ZIP_STORED) as z:
        for n, (b, jpg) in enumerate(zip(livros, capas)):
            isbn = b['isbn']
            if b['grupo'] == 'TAG' and len(da_tag.get(chave(b['titulo']), [])) == 1:
                isbn = da_tag[chave(b['titulo'])][0]
            d = fichas.get(isbn) or {}
            pag = d.get('page_count')
            nome = f'{n:03}.jpg'
            if jpg:
                z.writestr('capas/' + nome, jpg)
            x = dict(grupo=b['grupo'], titulo=b['titulo'], autores=[b['autor']] if b['autor'] else [], editora=EDITORA[b['grupo']], idioma='pt',
                     isbn=isbn, ano=b.get('ano') or d.get('year'),
                     # Número redondo no registro é previsão feita antes de o livro existir.
                     paginas=pag if pag and pag % 50 else None, capa=nome if jpg else None, endereco=None if jpg else b['url'])
            saida.append({k: v for k, v in x.items() if v})
        z.writestr('pacote.json', json.dumps(dict(versao=1, nome='Livros dos clubes', livros=saida), ensure_ascii=False, indent=1))
    print(len(saida), 'livros;', sum('isbn' in x for x in saida), 'com ISBN;', sum('paginas' in x for x in saida), 'com páginas;', [x['titulo'] for x in saida if 'capa' not in x], 'sem capa no arquivo;', os.path.getsize(o.saida) // 1024, 'KB')


if __name__ == '__main__':
    main()
