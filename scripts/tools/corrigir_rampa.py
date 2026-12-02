"""
Corrige a rampa tonal de um sprite gerado por IA, sem redesenhar nada.

Problema real, medido no PixelLab: o modelo usa o tom de SOMBRA do âmbar
(#B8873F) como pelagem base e enche 44% do sprite com quase-preto — roseta,
contorno e sombra tudo na mesma cor. O resultado lê como "escuro" e não como a
onça amarelo-dourada que o TDE1 descreve.

Solução: separar os dois usos do escuro. Contorno é o que toca o fundo
transparente; roseta e sombra são o escuro do interior. Feito isso:

  contorno  -> Noite #101D24        (fica escuro, é o que ele quer)
  interior  -> Âmbar sombra #B8873F (roseta vira mancha, não buraco)
  base      -> Âmbar #E9B96E        (a pelagem que o documento pede)

O que este script NÃO faz: mudar anatomia, corrigir direção errada ou criar
roseta onde o modelo não desenhou. Ele conserta cor, não desenho.

Uso:
  python3 scripts/tools/corrigir_rampa.py --entrada tmp/pixellab/u_0.png \\
      --saida tmp/corrigido.png --clarear
"""
import argparse
import os
import sys

from PIL import Image

NOTTE = (0x10, 0x1D, 0x24)
AMBAR_SOMBRA = (0xB8, 0x87, 0x3F)
AMBAR = (0xE9, 0xB9, 0x6E)
MARFIM = (0xF4, 0xE8, 0xC9)

# Limiar de "escuro": soma RGB abaixo disto é contorno ou roseta.
LIMIAR_ESCURO = 150


def _vizinhos(x, y, larg, alt):
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        nx, ny = x + dx, y + dy
        if 0 <= nx < larg and 0 <= ny < alt:
            yield nx, ny


def segregar_contorno(img):
    """Devolve (imagem_corrigida, contagem) separando contorno de roseta.

    Contorno: pixel escuro com pelo menos um vizinho transparente.
    Roseta: pixel escuro cercado de pixel opaco.
    """
    px = img.load()
    larg, alt = img.size
    contornos = 0
    rosetas = 0

    # 1. marca quem é contorno antes de mexer em qualquer pixel, senão a
    #    primeira pintura transforma roseta em contorno na segunda varredura
    marcas = []
    for y in range(alt):
        for x in range(larg):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if r + g + b < LIMIAR_ESCURO:
                externo = any(px[nx, ny][3] == 0 for nx, ny in _vizinhos(x, y, larg, alt))
                marcas.append((x, y, externo))

    for x, y, externo in marcas:
        if externo:
            px[x, y] = (*NOTTE, 255)
            contornos += 1
        else:
            px[x, y] = (*AMBAR_SOMBRA, 255)
            rosetas += 1

    return img, {"contorno": contornos, "roseta": rosetas}


def clarear_base(img, de_=(0xB8, 0x87, 0x3F), para=(0xE9, 0xB9, 0x6E),
                 tolerancia=14):
    """Troca o tom de sombra usado como pelagem pelo âmbar correto.

    Comparação por TOLERÂNCIA, não por igualdade exata. O modelo devolveu
    #B7873F quando a constante era #B8873F — um dígito a menos no verde — e
    a igualdade exata trocava zero pixel de pelagem. Correção de cor precisa
    de vizinhança, não de igualdade.

    Só troca o que sobrou DEPOIS da segregação, para não desfazer a separação
    entre contorno e roseta.
    """
    px = img.load()
    larg, alt = img.size
    trocados = 0
    for y in range(alt):
        for x in range(larg):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if (abs(r - de_[0]) <= tolerancia
                    and abs(g - de_[1]) <= tolerancia
                    and abs(b - de_[2]) <= tolerancia):
                px[x, y] = (*para, 255)
                trocados += 1
    return img, trocados


def relatorio(img):
    from collections import Counter
    c = Counter(p[:3] for p in list(img.getdata()) if p[3] > 0)
    tot = sum(c.values()) or 1
    linhas = []
    for cor, n in c.most_common():
        linhas.append((f"#{cor[0]:02X}{cor[1]:02X}{cor[2]:02X}", n, 100.0 * n / tot))
    return tot, linhas


def main():
    ap = argparse.ArgumentParser(description="Separa contorno de roseta e corrige a rampa tonal.")
    ap.add_argument("--entrada", required=True)
    ap.add_argument("--saida", required=True)
    ap.add_argument("--clarear", action="store_true",
                    help="troca o tom de sombra pela pelagem âmbar do documento")
    ap.add_argument("--escala", type=int, default=0, help="ampliar N vezes para inspeção")
    args = ap.parse_args()

    img = Image.open(args.entrada).convert("RGBA")
    tot_antes, linhas_antes = relatorio(img)

    img, contagem = segregar_contorno(img)
    trocados = 0
    if args.clarear:
        img, trocados = clarear_base(img)

    tot, linhas = relatorio(img)

    print(f"  entrada: {args.entrada} ({tot_antes}px opaco)")
    for hexa, n, pct in linhas_antes[:5]:
        print(f"    antes  {hexa}  {pct:5.1f}%")
    print(f"  contorno marcado: {contagem['contorno']}px")
    print(f"  roseta/sombra:    {contagem['roseta']}px")
    if args.clarear:
        print(f"  base clareada:    {trocados}px -> #E9B96E")
    print(f"  depois ({tot}px opaco):")
    for hexa, n, pct in linhas[:5]:
        print(f"    {hexa}  {pct:5.1f}%")

    os.makedirs(os.path.dirname(os.path.abspath(args.saida)), exist_ok=True)
    saida = img
    if args.escala:
        saida = img.resize((img.width * args.escala, img.height * args.escala), Image.NEAREST)
    saida.save(args.saida)
    print(f"  -> {args.saida}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
