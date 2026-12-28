#!/usr/bin/env python3
"""Capas do Clube de Literatura Clássica e da TAG: refaz packages/book_lookup/lib/src/club_table.dart.

    pip install pillow numpy
    python3 tools/clubes.py --pasta /tmp/clubes [--ver conferir.png]

Lê o catálogo público dos dois clubes. No repositório ficam só o título, o autor e o
ENDEREÇO de cada imagem; as imagens continuam no site deles e nada delas é copiado.

O Clube só mostra a caixa inteira, com o livro de pé e em perspectiva. Aqui se acham os
quatro cantos da frente do livro, para o app recortar e endireitar. Confira sempre com
--ver: um canto errado se corrige em CANTOS ou LARGURA.

Depois, acrescente os livros novos a clubes_edicoes.txt e clubes_obras.txt e rode
clubes_dados.py, que refaz as fichas na ordem desta tabela.
"""
import argparse, html, json, os, re, subprocess
from concurrent.futures import ThreadPoolExecutor

import numpy as np
from PIL import Image, ImageDraw

CLUBE = 'https://literaturaclassica.com.br'
TAG = 'https://taglivros.com'

# Final do ISBN 978-65-87036-xx de cada caixa (a ficha da CBL usa outros títulos).
ISBN = {
    'box-01': '007', 'box-02': '076', 'box-03': '083 090 106', 'box-04': '045', 'box-05': '052', 'box-06': '069', 'box-07': '038', 'box-08': '397',
    'box-09': '366', 'box-10': '380', 'box-11': '335', 'box-12': '359', 'box-13': '311', 'box-14': '281', 'box-15': '250', 'box-16': '236',
    'box-17': '205', 'box-18': '229', 'box-19': '182', 'box-20': '144', 'box-21': '168', 'box-22': '120', 'box-23': '137', 'box-24': '687',
    'box-25': '656', 'box-26': '663', 'box-27': '649', 'box-28': '632', 'box-29': '618', 'box-30': '564', 'box-31': '588', 'box-32': '557',
    'box-33': '533', 'box-34': '519', 'box-35': '441', 'box-36': '427', 'box-37': '410', 'box-38': '793', 'box-39': '762', 'box-40': '786',
    'box-41': '748', 'box-42': '755', 'box-43': '717', 'box-44': '823', 'box-45': '816', 'box-46': '861', 'box-50': '953', 'box-51': '977',
    'box-52': '991', 'especial-01': '465 472 496',
}
# Fotos em que outra coisa cobre um canto do livro: medidos à mão.
CANTOS = {
    'especial-02': [(.289, .158), (.589, .036), (.589, .934), (.272, .883)], 'especial-03': [(.544, .228), (.894, .205), (.892, .806), (.535, .853)],
    'box-61': [(.161, .19), (.51, .178), (.505, .703), (.172, .79)], 'box-15': [(.192, .084), (.619, .1), (.614, .698), (.225, .753)],
    'box-20': [(.197, .082), (.567, .095), (.561, .722), (.194, .80)], 'box-54': [(.186, .1), (.578, .128), (.575, .765), (.19, .842)],
    'box-55': [(.158, .098), (.536, .092), (.522, .703), (.172, .731)],
}
# Marcador encostado na borda direita: que parte da largura achada é mesmo o livro.
LARGURA = {'box-02': .91, 'box-06': .94, 'box-12': .905, 'box-18': .915, 'box-03': .96, 'box-09': .965, 'box-01': .89, 'box-10': .97, 'box-07': .965,
           'box-11': .96, 'box-19': .965, 'box-08': .965, 'box-37': .95, 'box-45': .925, 'box-36': .98}
# Miolo aparente em cima: quanto descer o canto esquerdo e o direito.
MIOLO = {'box-80-v2': (.02, .035), 'box-79': (.02, .035), 'box-78': (.015, .02), 'box-76': (.02, .035), 'box-22': (.015, .03)}


def baixa(u):
    r = subprocess.run(['curl', '-sfL', '-m', '30', '-A', 'Mozilla/5.0', u], capture_output=True)
    return r.stdout


def reta(xs, ys):
    best, rng = None, np.random.default_rng(1)
    for _ in range(400):
        i, j = rng.choice(len(xs), 2, replace=False)
        if abs(xs[i] - xs[j]) < len(xs) / 5:
            continue
        m = (ys[j] - ys[i]) / (xs[j] - xs[i])
        r = np.abs(ys - (ys[i] + m * (xs - xs[i]))) < 1.6
        if best is None or r.sum() > best[0]:
            best = (r.sum(), r)
    return np.polyfit(xs[best[1]], ys[best[1]], 1)


def cantos(arq, nome):
    """Os 4 cantos da frente do livro (a foto tem fundo transparente), em frações."""
    if nome in CANTOS:
        q = CANTOS[nome]
    else:
        a = np.array(Image.open(arq).convert('RGBA'))[..., 3] > 250
        H, W = a.shape
        top, bot = np.full(W, -1), np.full(W, -1)
        for x in range(W):
            ys = np.flatnonzero(a[:, x])
            if len(ys) < H * .05:
                continue
            d = np.flatnonzero(np.diff(ys) > 1)
            for s, e in zip(np.r_[0, d + 1], np.r_[d, len(ys) - 1]):
                if ys[e] - ys[s] > H * .3:
                    top[x], bot[x] = ys[s], ys[e]
                    break
        xs = np.flatnonzero(top >= 0)
        x0, xR = xs[0], xs[-1]
        for x in range(x0 + int(W * .25), W - 4):
            if top[x] < 0 or top[x + 3] < 0 or top[x + 3] - top[x] > H * .025:
                xR = x
                break
        c = np.arange(x0 + int((xR - x0) * .3), x0 + int((xR - x0) * .8))
        m0 = reta(c, top[c].astype(float))
        for x in range(x0 + int((xR - x0) * .75), xR):
            if all(top[z] - np.polyval(m0, z) > H * .006 for z in (x, x + 1, x + 2)):
                if xR - x < .1 * (xR - x0):
                    xR = x
                break
        seg = np.arange(x0 + 2, x0 + int((xR - x0) * .45))
        seg = seg[bot[seg] > 0]
        xL = int(seg[np.argmax(bot[seg])])
        c = np.arange(xL + 6, xR - 3)
        mt, mb = reta(c, top[c].astype(float)), reta(c, bot[c].astype(float))
        q = [(x / W, float(np.polyval(m, x)) / H) for m, x in ((mt, xL), (mt, xR), (mb, xR), (mb, xL))]
    if nome in LARGURA:
        f, (a, b, c, d) = LARGURA[nome], q
        m = lambda p, r: (p[0] + f * (r[0] - p[0]), p[1] + f * (r[1] - p[1]))
        q = [a, m(a, b), m(d, c), d]
    if nome in MIOLO:
        l, r = MIOLO[nome]
        q = [(q[0][0], q[0][1] + l), (q[1][0], q[1][1] + r), q[2], q[3]]
    # Um fio para dentro: a quina do livro não entra na capa.
    cx, cy = sum(p[0] for p in q) / 4, sum(p[1] for p in q) / 4
    return [(round(x + (.006 if x < cx else -.006), 3), round(y + (.006 if y < cy else -.006), 3)) for x, y in q]


def endireita(arq, q, w=200, h=300):
    im = Image.open(arq).convert('RGBA')
    A, B = [], []
    for (x, y), (fx, fy) in zip([(0, 0), (w, 0), (w, h), (0, h)], q):
        u, v = fx * im.width, fy * im.height
        A += [[x, y, 1, 0, 0, 0, -u * x, -u * y], [0, 0, 0, x, y, 1, -v * x, -v * y]]
        B += [u, v]
    c = np.linalg.solve(np.array(A, float), np.array(B, float))
    b = Image.new('RGBA', (w, h), (255, 0, 255, 255))
    b.alpha_composite(im.transform((w, h), Image.PERSPECTIVE, tuple(c), Image.BICUBIC))
    return b.convert('RGB')


def do_clube(pasta):
    h = baixa(CLUBE + '/catalogo').decode()
    out = []
    for bloco in h.split('/images/catalogo/')[1:]:
        arq = re.match(r'([\w-]+)\.webp', bloco)
        t, a = re.search(r'<h3[^>]*>(.*?)</h3>', bloco, re.S), re.search(r'</h3>\s*<p[^>]*>(.*?)</p>', bloco, re.S)
        if not arq or not t or any(o[0] == arq[1] for o in out):
            continue
        limpa = lambda s: html.unescape(re.sub(r'<[^>]*>', '', s)).strip()
        titulo, autor = limpa(t[1]), limpa(a[1]) if a else ''
        if titulo.startswith('Planner'):
            continue
        out.append((arq[1], titulo, '' if autor == 'Autor desconhecido' else autor))

    def um(x):
        f = os.path.join(pasta, x[0] + '.webp')
        if not os.path.exists(f):
            open(f, 'wb').write(baixa(f'{CLUBE}/images/catalogo/{x[0]}.webp'))
        return x + (cantos(f, x[0]),)
    with ThreadPoolExecutor(4) as p:
        return list(p.map(um, out))


def da_tag():
    itens = []
    for n in range(1, 20):
        b = baixa(f'{TAG}/wp-json/wp/v2/kits_passados?per_page=100&page={n}&_embed=wp:featuredmedia')
        if not b:
            break
        itens += json.loads(b)

    def um(x):
        m = (x.get('_embedded') or {}).get('wp:featuredmedia', [{}])[0]
        if not m.get('source_url'):
            return None
        d = m['media_details']
        s = sorted((v['width'], v['source_url']) for v in d.get('sizes', {}).values() if v['width'] >= 600 and .5 < v['width'] / v['height'] < .8)
        u = s[0][1] if s and d['width'] > 1000 else m['source_url']
        t = re.sub(r'\s+', ' ', html.unescape(re.sub(r'<[^>]*>', '|', baixa(x['link']).decode(errors='replace'))))
        a = re.search(r'\|\s*autor[aes]*(?:\(a\))?\s*:\s*[|\s]*([^|]{3,90}?)\s*\|', t, re.I)
        autor = re.sub(r'QuếMai', 'Quế Mai', a[1]) if a else ''
        return html.unescape(x['title']['rendered']).strip(), autor, u, int(x['date'][:4])
    with ThreadPoolExecutor(6) as p:
        return [r for r in p.map(um, itens) if r]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--pasta', required=True)
    ap.add_argument('--ver')
    o = ap.parse_args()
    os.makedirs(o.pasta, exist_ok=True)
    clube, tag = do_clube(o.pasta), da_tag()
    sem = [t[0] for t in tag if not t[1]]
    assert len(clube) > 80 and len(tag) > 160 and not sem, (len(clube), len(tag), sem)
    s = lambda t: "'" + t.replace('\\', r'\\').replace("'", r"\'").replace('$', r'\$') + "'"
    raiz = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
    with open(os.path.join(raiz, 'packages/book_lookup/lib/src/club_table.dart'), 'w') as f:
        f.write('// Feito por tools/clubes.py; não edite à mão.\n// ignore_for_file: lines_longer_than_80_chars\n\n')
        f.write('/// Clube de Literatura Clássica: foto, título, autor, finais do ISBN 978-65-87036 e os\n'
                '/// cantos da frente do livro na foto (x,y em milésimos, a partir do alto à esquerda).\n'
                'const clubeTable = <(String, String, String, String, String)>[\n')
        for n, t, a, q in clube:
            f.write(f"  ({s(n)}, {s(t)}, {s(a)}, {s(ISBN.get(n, ''))}, {s(','.join(str(round(v * 1000)) for p in q for v in p))}),\n")
        f.write('];\n\n/// TAG: título, autor, endereço da capa e ano da caixinha.\nconst tagTable = <(String, String, String, int)>[\n')
        for t, a, u, y in tag:
            f.write(f'  ({s(t)}, {s(a)}, {s(u)}, {y}),\n')
        f.write('];\n')
    print(len(clube), 'do Clube;', len(tag), 'da TAG')
    if o.ver:
        im = Image.new('RGB', (15 * 170, (len(clube) + 14) // 15 * 268), 'white')
        d = ImageDraw.Draw(im)
        for k, (n, _, _, q) in enumerate(clube):
            im.paste(endireita(os.path.join(o.pasta, n + '.webp'), q, 164, 246), (k % 15 * 170, k // 15 * 268 + 16))
            d.text((k % 15 * 170, k // 15 * 268 + 2), n, fill='black')
        im.save(o.ver)


if __name__ == '__main__':
    main()
