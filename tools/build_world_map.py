"""Gera assets/world.txt: os países do mapa-múndi, já projetados e simplificados.

Entrada: `countries-50m.json` do pacote npm `world-atlas` (licença ISC), que por
sua vez vem do Natural Earth (domínio público), e o GeoJSON do Natural Earth só
para casar o número ISO com a sigla de duas letras.

    python3 tools/build_world_map.py countries-50m.json ne_50m_admin_0_countries.geojson assets/world.txt

Uma linha por país: `SIGLA cx cy|x,y dx,dy dx,dy…|x,y …` (cada trecho depois da
barra é um contorno; o primeiro ponto é absoluto, os outros são passos). A
projeção é a Equal Earth, que guarda a proporção das áreas; o desenho ocupa
0..4000 de largura. As fronteiras são simplificadas por arco, então dois vizinhos
continuam encostados.
"""
import json, math, sys

topo = json.load(open(sys.argv[1]))
ne = json.load(open(sys.argv[2]))
n3 = {}
for f in ne['features']:
    p = f['properties']
    if p['ISO_A2_EH'] != '-99':
        n3[p['ISO_N3_EH']] = p['ISO_A2_EH']
# Várias terras repetem a sigla do país (as ilhas Ashmore também são AU): vale a de
# mais gente.
label = {}
for f in sorted(ne['features'], key=lambda f: f['properties']['POP_EST']):
    label[f['properties']['ISO_A2_EH']] = (f['properties']['LABEL_X'], f['properties']['LABEL_Y'])
EXTRA = {'Kosovo': 'XK', 'Somaliland': 'SO', 'N. Cyprus': 'CY'}
SKIP = {'AQ'}

A1, A2, A3, A4 = 1.340264, -0.081106, 0.000893, 0.003796
M = math.sqrt(3) / 2
def project(lon, lat):
    # O meridiano central vai um pouco para leste: a ponta da Rússia não fica cortada.
    lon -= 11
    if lon < -180: lon += 360
    l, f = math.radians(lon), math.asin(M * math.sin(math.radians(lat)))
    f2 = f * f; f6 = f2 ** 3
    x = l * math.cos(f) / (M * (A1 + 3 * A2 * f2 + f6 * (7 * A3 + 9 * A4 * f2)))
    y = f * (A1 + A2 * f2 + f6 * (A3 + A4 * f2))
    return x, y
XM = project(-169.0001 + 360, 0)[0]
XM = abs(project(-168.9, 0)[0])
K = 2000 / XM
TOP = project(11, 83.7)[1]
def pt(lon, lat):
    x, y = project(lon, lat)
    return (x * K + 2000, (TOP - y) * K)

sx, sy = topo['transform']['scale']; tx, ty = topo['transform']['translate']
def simplify(ps, tol):
    if len(ps) < 3: return ps
    keep = [False] * len(ps); keep[0] = keep[-1] = True
    if ps[0] == ps[-1]:
        far = max(range(len(ps)), key=lambda i: (ps[i][0]-ps[0][0])**2 + (ps[i][1]-ps[0][1])**2)
        keep[far] = True; st = [(0, far), (far, len(ps)-1)]
    else:
        st = [(0, len(ps)-1)]
    while st:
        a, b = st.pop()
        (ax, ay), (bx, by) = ps[a], ps[b]
        dx, dy = bx-ax, by-ay; L = math.hypot(dx, dy) or 1e-9
        worst, wi = 0, -1
        for i in range(a+1, b):
            d = abs((ps[i][0]-ax)*dy - (ps[i][1]-ay)*dx) / L if L > 1e-6 else math.hypot(ps[i][0]-ax, ps[i][1]-ay)
            if d > worst: worst, wi = d, i
        if worst > tol:
            keep[wi] = True; st += [(a, wi), (wi, b)]
    return [p for p, k in zip(ps, keep) if k]

arcs = []
for a in topo['arcs']:
    x = y = 0; out = []
    for dx, dy in a:
        x += dx; y += dy
        out.append((x*sx+tx, y*sy+ty))
    arcs.append(out)
TOL = 1.6
arcs = [simplify([pt(*p) for p in a], TOL) for a in arcs]

def ring(ids):
    out = []
    for i in ids:
        a = arcs[i] if i >= 0 else arcs[~i][::-1]
        out += a if not out else a[1:]
    return out
def area(r):
    return abs(sum(r[i][0]*r[(i+1)%len(r)][1] - r[(i+1)%len(r)][0]*r[i][1] for i in range(len(r)))) / 2

countries = {}
for g in topo['objects']['countries']['geometries']:
    code = n3.get(g.get('id')) or EXTRA.get(g['properties']['name'])
    if code is None or code in SKIP:
        if code is None: print('sem sigla:', g['properties']['name'])
        continue
    polys = g['arcs'] if g['type'] == 'MultiPolygon' else [g['arcs']]
    rs = []
    for poly in polys:
        for h in poly: rs.append(ring(h))
    countries.setdefault(code, []).extend(rs)

lines = []
for code in sorted(countries):
    rs = sorted(countries[code], key=area, reverse=True)
    # Atravessar a borda do mapa vira um risco de ponta a ponta: fora.
    rs = [r for r in rs if max(p[0] for p in r) - min(p[0] for p in r) < 2500]
    rs = [r for i, r in enumerate(rs) if len(r) > 3 and (i == 0 or area(r) > 14)]
    lon, lat = label[code]; cx, cy = pt(lon, lat)
    parts = [f'{code} {round(cx)} {round(cy)}']
    for r in rs:
        q = []
        for p in r:
            t = (round(p[0]), round(p[1]))
            if not q or q[-1] != t: q.append(t)
        if len(q) > 1 and q[0] == q[-1]: q.pop()
        if len(q) < 3: continue
        s = [f'{q[0][0]},{q[0][1]}'] + [f'{b[0]-a[0]},{b[1]-a[1]}' for a, b in zip(q, q[1:])]
        parts.append(' '.join(s))
    lines.append('|'.join(parts))
H = round(max(pt(l, -56)[1] for l in (-70, 11)))
open(sys.argv[3], 'w').write(f'4000 {H}\n' + '\n'.join(lines) + '\n')
print(len(lines), 'países, altura', H)
