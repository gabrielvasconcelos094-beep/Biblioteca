#!/usr/bin/env python3
"""Faz o pacote com os livros do Clube de Literatura Clássica e da TAG, para importar no Biblio.

    pip install pillow numpy
    python3 tools/pacote_clubes.py --pasta /tmp/clubes --saida /tmp/Livros-dos-clubes.zip [--sinopses tag.json]

Usa a tabela que o app traz (club_table.dart, feita por clubes.py) e os dados de
clubes_edicoes.txt e clubes_obras.txt. As capas são dos clubes, e as sinopses da TAG
(--sinopses, {"título": "texto"}) são dela: o arquivo é para uso de quem tem os livros, e
nem ele nem elas entram no repositório.
"""
import argparse, io, json, os, re, zipfile
from concurrent.futures import ThreadPoolExecutor

from PIL import Image

from clubes import CLUBE, baixa, endireita
from clubes_dados import fatos

EDITORA = {'Clube': 'Clube de Literatura Clássica', 'TAG': 'TAG - Experiências Literárias'}
ALTURA = 480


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
        n = [int(v) / 1000 for v in b['cantos'].split(',')]
        im = endireita(f, list(zip(n[::2], n[1::2])), ALTURA * 2 // 3, ALTURA)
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
    ap.add_argument('--sinopses')
    o = ap.parse_args()
    os.makedirs(o.pasta, exist_ok=True)
    livros = fatos()
    da_tag = json.load(open(o.sinopses)) if o.sinopses else {}
    with ThreadPoolExecutor(8) as p:
        capas = list(p.map(lambda b: capa(b, o.pasta), livros))
    saida = []
    with zipfile.ZipFile(o.saida, 'w', zipfile.ZIP_STORED) as z:
        for n, (b, jpg) in enumerate(zip(livros, capas)):
            nome = f'{n:03}.jpg'
            if jpg:
                z.writestr('capas/' + nome, jpg)
            x = dict(grupo=b['grupo'], titulo=b['titulo'], autores=[b['autor']] if b['autor'] else [], editora=EDITORA[b['grupo']],
                     edicao=b['edicao'], ano=b['ano'], paginas=b['paginas'], isbn=b['isbn'],
                     outros_isbn=['9786587036' + f for f in b.get('finais', [])] if not b['isbn'] else [],
                     idioma='pt', traducao=b['traducao'], idioma_original=b['idioma_original'], pais=b['pais'], ano_obra=b['ano_obra'],
                     sinopse=b.get('sinopse') or da_tag.get(b['titulo']), capa=nome if jpg else None, endereco=None if jpg else b['url'])
            saida.append({k: v for k, v in x.items() if v})
        z.writestr('pacote.json', json.dumps(dict(versao=1, nome='Livros dos clubes', livros=saida), ensure_ascii=False, indent=1))
    print(len(saida), 'livros;', ', '.join(f'{sum(k in x for x in saida)} com {k}' for k in ('capa', 'edicao', 'ano', 'paginas', 'isbn', 'traducao', 'idioma_original', 'pais', 'ano_obra', 'sinopse')) + ';', os.path.getsize(o.saida) // 1024, 'KB')


if __name__ == '__main__':
    main()
