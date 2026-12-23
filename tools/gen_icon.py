"""Desenha o ícone da Biblioteca e gera todos os formatos do Android.

O desenho: três livros em pé na tábua e um puxado para fora da fileira, o mesmo
gesto que o Localizador usa para mostrar onde está o livro procurado.

Uso: python3 tools/gen_icon.py   (precisa de Pillow)
"""
import math
import os

from PIL import Image, ImageDraw

RES = os.path.join(os.path.dirname(__file__), '..', 'android', 'app', 'src', 'main', 'res')

# Coordenadas no quadro de 108 do ícone adaptável; tudo cabe no círculo de 66.
TEAL_TOP, TEAL_BOTTOM = '#0B8F8F', '#006B6C'
CREAM, GOLD, SKY, PLANK = '#F7EFDC', '#FDC500', '#A9DCD7', '#E3C9A0'
PLANK_Y = 72.0
SCALE = .88


def rotated(points, angle, cx, cy):
    a = math.radians(angle)
    return [(cx + (x - cx) * math.cos(a) - (y - cy) * math.sin(a),
             cy + (x - cx) * math.sin(a) + (y - cy) * math.cos(a)) for x, y in points]


def box(x, y, w, h, r=0.0):
    """Retângulo; com [r], cantos redondos feitos de pequenos segmentos."""
    if r == 0:
        return [(x, y), (x + w, y), (x + w, y + h), (x, y + h)]
    out = []
    for cx, cy, a0 in ((x + w - r, y + r, -90), (x + w - r, y + h - r, 0), (x + r, y + h - r, 90), (x + r, y + r, 180)):
        for i in range(5):
            a = math.radians(a0 + i * 22.5)
            out.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return out


# (cor, pontos, é_filete)
def shapes():
    out = []

    def spine(color, band, x, top, w, bottom=PLANK_Y, angle=0):
        pivot = (x, bottom)
        out.append((color, rotated(box(x, top, w, bottom - top, 1.3), angle, *pivot), False))
        for y in (top + 5.2, bottom - 7.4):
            out.append((band, rotated(box(x, y, w, 1.7), angle, *pivot), True))

    spine(CREAM, '#C9B78E', 29.5, 42.5, 9.2)
    # O livro que se procura: puxado para fora da fileira, na cor de destaque.
    spine(GOLD, '#B98600', 40.2, 27.5, 10, bottom=63.5)
    spine(SKY, '#4FA39F', 51.7, 38.5, 9.4)
    # Encostado nos outros, como sempre há um.
    spine(CREAM, '#C9B78E', 67.6, 42.5, 8.2, angle=-13)
    out.append((PLANK, box(26, PLANK_Y, 56, 4.4, .8), False))
    # Folga em volta, para o recorte redondo não encostar na tábua.
    return [(c, [(54 + (x - 54) * SCALE, 54 + (y - 51.5) * SCALE) for x, y in p], band) for c, p, band in out]


def path(points):
    return 'M' + ' L'.join(f'{x:.2f},{y:.2f}' for x, y in points) + ' Z'


def argb(c):
    """#RRGGBBAA -> #AARRGGBB (ordem do Android)."""
    return c if len(c) == 7 else '#' + c[7:9] + c[1:7]


def vector(name, items, size=108, viewport=108, header=''):
    body = '\n'.join(f'    <path android:fillColor="{argb(c)}" android:pathData="{path(p)}"/>' for c, p in items)
    xml = f'''<?xml version="1.0" encoding="utf-8"?>
<!-- Gerado por tools/gen_icon.py -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="{size}dp"
    android:height="{size}dp"
    android:viewportWidth="{viewport}"
    android:viewportHeight="{viewport}">{header}
{body}
</vector>
'''
    os.makedirs(os.path.join(RES, 'drawable'), exist_ok=True)
    with open(os.path.join(RES, 'drawable', name + '.xml'), 'w') as f:
        f.write(xml)


def write(rel, text):
    f = os.path.join(RES, rel)
    os.makedirs(os.path.dirname(f), exist_ok=True)
    with open(f, 'w') as h:
        h.write(text)


def flat(color):
    """Uma cor só, sem os filetes."""
    return [(color, p) for _, p, band in shapes() if not band]


def png(px, round_corners=True):
    k = 8
    s = px * k
    im = Image.new('RGBA', (s, s))
    # fundo em degradê
    a, b = [tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) for c in (TEAL_TOP, TEAL_BOTTOM)]
    bg = Image.new('RGBA', (1, s))
    for y in range(s):
        t = y / (s - 1)
        bg.putpixel((0, y), tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3)) + (255,))
    bg = bg.resize((s, s))
    # o recorte do lançador antigo mostra os 72 centrais do quadro de 108
    f = s / 72
    layer = bg.copy()
    d = ImageDraw.Draw(layer, 'RGBA')
    for c, pts, _ in shapes():
        rgba = tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)) + ((int(c[7:9], 16),) if len(c) == 9 else (255,))
        d.polygon([((x - 18) * f, (y - 18) * f) for x, y in pts], fill=rgba)
    mask = Image.new('L', (s, s), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, s - 1, s - 1], radius=s * .22 if round_corners else 0, fill=255)
    im.paste(layer, (0, 0), mask)
    return im.resize((px, px), Image.LANCZOS)


def main():
    vector('ic_launcher_foreground', [(c, p) for c, p, _ in shapes()])
    vector('ic_launcher_monochrome', flat('#FFFFFF'))
    write('drawable/ic_launcher_background.xml', f'''<?xml version="1.0" encoding="utf-8"?>
<!-- Gerado por tools/gen_icon.py -->
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <gradient android:angle="270" android:startColor="{TEAL_TOP}" android:endColor="{TEAL_BOTTOM}"/>
</shape>
''')
    write('mipmap-anydpi-v26/ic_launcher.xml', '''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background"/>
    <foreground android:drawable="@drawable/ic_launcher_foreground"/>
    <monochrome android:drawable="@drawable/ic_launcher_monochrome"/>
</adaptive-icon>
''')
    # Barra de status: a mesma fileira, ocupando o quadro de 24 inteiro.
    k = 22 / 50
    small = [('#FFFFFF', [((x - 29) * k + 1, (y - 30) * k + 1) for x, y in p]) for _, p in flat('#FFFFFF')]
    vector('ic_stat_book', small, size=24, viewport=24)
    for name, px in {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}.items():
        png(px).save(os.path.join(RES, f'mipmap-{name}', 'ic_launcher.png'), optimize=True)


if __name__ == '__main__':
    main()
