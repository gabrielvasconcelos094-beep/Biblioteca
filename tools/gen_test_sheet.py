#!/usr/bin/env python3
"""Gera a folha de códigos de teste do leitor ISBN (EAN-13) em SVG/HTML.

Uso: python3 tools/gen_test_sheet.py docs/testes
Cada código é codificado por este script (tabelas L/G/R + paridade do 1.º dígito) e
precisa ser validado por um decodificador independente (ver --verify, que usa zxing-cpp).
Os códigos NÃO são necessariamente livros reais: servem para testar leitura e validação.
"""
import sys, html, pathlib

L = ["0001101","0011001","0010011","0111101","0100011","0110001","0101111","0111011","0110111","0001011"]
G = ["0100111","0110011","0011011","0100001","0011101","0111001","0000101","0010001","0001001","0010111"]
R = ["1110010","1100110","1101100","1000010","1011100","1001110","1010000","1000100","1001000","1110100"]
PAR = ["LLLLLL","LLGLGG","LLGGLG","LLGGGL","LGLLGG","LGGLLG","LGGGLL","LGLGLG","LGLGGL","LGGLGL"]

def check(d12: str) -> int:
    s = sum(int(c) * (1 if i % 2 == 0 else 3) for i, c in enumerate(d12))
    return (10 - s % 10) % 10

def bits(ean13: str) -> str:
    d = [int(c) for c in ean13]
    out = "101"
    for i, p in enumerate(PAR[d[0]]):
        out += (L if p == "L" else G)[d[1 + i]]
    out += "01010"
    for i in range(6):
        out += R[d[7 + i]]
    return out + "101"

def svg(ean13: str, module=3, height=110) -> str:
    b = bits(ean13)
    quiet = 9 * module
    w = len(b) * module + 2 * quiet
    rects = []
    i = 0
    while i < len(b):
        if b[i] == "1":
            j = i
            while j < len(b) and b[j] == "1":
                j += 1
            rects.append(f'<rect x="{quiet + i*module}" y="6" width="{(j-i)*module}" height="{height}"/>')
            i = j
        else:
            i += 1
    txt = f'<text x="{w/2}" y="{height+26}" text-anchor="middle" font-family="monospace" font-size="17" letter-spacing="2">{ean13[0]} {ean13[1:7]} {ean13[7:]}</text>'
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {height+34}" width="{w}" height="{height+34}">'
            f'<rect width="100%" height="100%" fill="#fff"/><g fill="#000">{"".join(rects)}</g>{txt}</svg>')

def with_check(d12: str) -> str:
    return d12 + str(check(d12))

CASES = [
    ("T1", "ISBN 978 válido", "9780140328721", "Aceitar → consultar → card"),
    ("T2", "ISBN 978 válido (Gatsby)", "9780743273565", "Aceitar → consultar → card"),
    ("T3", "ISBN 979-10 válido", with_check("979103230569"), "Aceitar (pode não existir nos provedores)"),
    ("T4", "ISBN 978-85 (Brasil), sugere idioma pt", with_check("978853591484"), "Aceitar; idioma sugerido = Português"),
    ("T5", "Dígito verificador ERRADO", "9780140328722", "Rejeitar: ‘dígito verificador inválido’ (o ML Kit pode nem ler)"),
    ("T6", "Produto comum 789… (não é livro)", with_check("789100010010"), "Rejeitar: ‘não é de um livro’"),
    ("T7", "ISSN 977 (revista)", with_check("977123456789"), "Rejeitar: ‘revista/periódico’"),
    ("T8", "ISMN 979-0 (partitura)", with_check("979000000000"), "Rejeitar: ‘partitura musical’"),
]

def main(out: str):
    d = pathlib.Path(out); d.mkdir(parents=True, exist_ok=True)
    cells = []
    for tid, name, code, expect in CASES:
        (d / f"{tid}-{code}.svg").write_text(svg(code), encoding="utf-8")
        cells.append(f'<div class="c"><b>{tid}</b> — {html.escape(name)}<div class="e">Esperado: {html.escape(expect)}</div>{svg(code)}</div>')
    page = ("<!doctype html><meta charset=utf-8><title>Folha de códigos de teste — Biblioteca</title>"
            "<style>body{font:14px sans-serif;margin:16px}.c{display:inline-block;margin:10px;padding:10px;border:1px solid #bbb;page-break-inside:avoid}"
            ".e{color:#555;font-size:12px;margin:2px 0 6px}</style>"
            "<h2>Folha de códigos de teste do leitor ISBN</h2>"
            "<p>Imprima em 100% (sem ajustar à página). Teste também em tamanhos menores, inclinado, com pouca luz, perto das bordas e levemente borrado.</p>"
            + "".join(cells))
    (d / "folha-de-codigos.html").write_text(page, encoding="utf-8")
    print("ok:", len(CASES), "códigos em", d)

if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "docs/testes")
