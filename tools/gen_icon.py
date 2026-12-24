"""Gera os ícones do Android a partir do logotipo do Biblio.

O desenho é o de marca/biblio-icone.svg (a letra fenícia Beth), lido dali: cor
do fundo, cor e grossura do traço e os pontos. Aqui nada é redesenhado.

Uso: python3 tools/gen_icon.py   (precisa de Pillow)
"""
import os
import re

from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
RES = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res')

SVG = open(os.path.join(ROOT, 'marca', 'biblio-icone.svg'), encoding='utf-8').read()
GROUND = re.search(r'<rect[^>]*fill="(#\w{6})"', SVG).group(1)
INK = re.search(r'stroke="(#\w{6})"', SVG).group(1)
WIDTH = float(re.search(r'stroke-width="([\d.]+)"', SVG).group(1))
POINTS = [tuple(map(float, p)) for p in re.findall(r'[ML]?\s*([\d.]+) ([\d.]+)', re.search(r'<path d="([^"]+)"', SVG).group(1))]


def write(rel, text):
    f = os.path.join(RES, rel)
    os.makedirs(os.path.dirname(f), exist_ok=True)
    with open(f, 'w') as h:
        h.write(text)


def vector(name, color, size=108, scale=1.0):
    """O traço num quadro de [size]; [scale] sobre o quadro de 108 do original, centrado."""
    xs, ys = [p[0] for p in POINTS], [p[1] for p in POINTS]
    cx, cy = (54, 54) if scale == 1 else ((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2)
    d = 'M' + ' L'.join(f'{size / 2 + (x - cx) * scale:g},{size / 2 + (y - cy) * scale:g}' for x, y in POINTS)
    write(f'drawable/{name}.xml', f'''<?xml version="1.0" encoding="utf-8"?>
<!-- Gerado por tools/gen_icon.py -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="{size}dp"
    android:height="{size}dp"
    android:viewportWidth="{size}"
    android:viewportHeight="{size}">
    <path
        android:pathData="{d}"
        android:strokeColor="{color}"
        android:strokeWidth="{WIDTH * scale:g}"
        android:strokeLineCap="round"
        android:strokeLineJoin="round"/>
</vector>
''')


def png(px):
    k = 8
    s = px * k
    f = s / 72  # o lançador antigo mostra os 72 centrais do quadro de 108
    im = Image.new('RGBA', (s, s))
    layer = Image.new('RGBA', (s, s), GROUND)
    d = ImageDraw.Draw(layer)
    pts = [((x - 18) * f, (y - 18) * f) for x, y in POINTS]
    d.line(pts, fill=INK, width=round(WIDTH * f))
    r = WIDTH * f / 2
    for x, y in pts:
        d.ellipse([x - r, y - r, x + r, y + r], fill=INK)
    mask = Image.new('L', (s, s), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, s - 1, s - 1], radius=s * .22, fill=255)
    im.paste(layer, (0, 0), mask)
    return im.resize((px, px), Image.LANCZOS)


def main():
    vector('ic_launcher_foreground', INK)
    vector('ic_launcher_monochrome', '#FFFFFF')
    # Barra de status: o traço ocupa o quadro de 24 quase inteiro.
    vector('ic_stat_book', '#FFFFFF', size=24, scale=.35)
    write('drawable/ic_launcher_background.xml', f'''<?xml version="1.0" encoding="utf-8"?>
<!-- Gerado por tools/gen_icon.py -->
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <solid android:color="{GROUND}"/>
</shape>
''')
    write('mipmap-anydpi-v26/ic_launcher.xml', '''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background"/>
    <foreground android:drawable="@drawable/ic_launcher_foreground"/>
    <monochrome android:drawable="@drawable/ic_launcher_monochrome"/>
</adaptive-icon>
''')
    for name, px in {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}.items():
        png(px).save(os.path.join(RES, f'mipmap-{name}', 'ic_launcher.png'), optimize=True)


if __name__ == '__main__':
    main()
