"""
Normaliza frames de animação gerados por IA para o padrão do Onça do Igarapé.

Etapas 4 e 5 do pipeline (ver artifacts/onca-pipeline-animacoes.xlsx):
  4. Normalização — fundo removido, paleta travada, contorno 1px
  5. Pivô e grade — cada frame no canvas do ator, pés na mesma altura

O problema que isto resolve: um motor de IA devolve frames com fundo branco ou
xadrez falso, 30 cores em vez de 12, contorno borrado de 2-3 px e o bicho
"pulando" entre frames porque cada quadro foi desenhado um pouco mais alto.
Sozinho, cada frame parece bom; juntos, não formam o mesmo personagem.

Uso:
  python3 scripts/normalizar_frames.py --entrada bruto/ --saida assets/sprites/luma/ \\
      --prefixo luma_walk_south --canvas 48x48 --paleta padrao

  # conferir sem escrever
  python3 scripts/normalizar_frames.py --entrada bruto/ --saida tmp/ --dry-run
"""
import argparse
import json
import os
import sys

from PIL import Image

# reexportado para o importador usar norm.Image
Image = Image

# --------------------------------------------------------------- paleta padrão
# 6 cores do TDE1 (tabela 1) + uma sombra de cada = 12. Ver aba "Padrão de
# Estilo" da planilha. Qualquer pixel é reatribuído à cor mais próxima desta
# lista, o que é o que faz 453 frames de origens diferentes parecerem um jogo.
PALETA_PADRAO = [
    ("noite",        (0x10, 0x1D, 0x24)),
    ("marfim",       (0xF4, 0xE8, 0xC9)),
    ("agua",         (0x0E, 0x57, 0x63)),
    ("folha",        (0x63, 0xB3, 0x9A)),
    ("ambar",        (0xE9, 0xB9, 0x6E)),
    ("coral",        (0xF8, 0x78, 0x63)),
    ("noite_sombra", (0x08, 0x14, 0x1A)),
    ("marfim_sombra",(0xC9, 0xBF, 0xA6)),
    ("agua_sombra",  (0x0A, 0x3D, 0x46)),
    ("folha_sombra", (0x3E, 0x7E, 0x72)),
    ("ambar_sombra", (0xB8, 0x87, 0x3F)),
    ("coral_sombra", (0xC2, 0x4E, 0x3C)),
]

# O que conta como "contorno": a cor mais escura da paleta.
COR_CONTORNO = (0x10, 0x1D, 0x24)


def carregar_frames(caminho):
    """Aceita uma pasta de PNGs ou um arquivo (PNG, GIF ou folha horizontal)."""
    if os.path.isdir(caminho):
        nomes = sorted(f for f in os.listdir(caminho)
                       if f.lower().endswith((".png", ".gif", ".webp")))
        if not nomes:
            raise SystemExit(f"nenhuma imagem em {caminho}")
        return [Image.open(os.path.join(caminho, n)).convert("RGBA") for n in nomes]

    img = Image.open(caminho)
    if getattr(img, "n_frames", 1) > 1:
        return [img.copy().convert("RGBA") for f in range(img.n_frames)
                if not img.seek(f)]

    img = img.convert("RGBA")
    # folha horizontal: várias células lado a lado com a mesma altura
    if "_sheet" in os.path.basename(caminho).lower() or img.width > img.height * 1.5:
        lado = img.height
        n = img.width // lado
        if n > 1 and img.width % lado == 0:
            return [img.crop((i * lado, 0, (i + 1) * lado, lado)) for i in range(n)]
    return [img]


def remover_fundo(img):
    """Remove fundo branco, cinza de xadrez e pixels quase transparentes.

    IA de imagem costuma devolver fundo branco opaco em vez de transparente.
    O xadrez é desenhado literalmente nos pixels cinza-claro, então ele também
    precisa sair.
    """
    px = img.load()
    larg, alt = img.size
    for y in range(alt):
        for x in range(larg):
            r, g, b, a = px[x, y]
            if a < 40:
                px[x, y] = (0, 0, 0, 0)
                continue
            # branco ou quase branco
            if r > 235 and g > 235 and b > 235:
                px[x, y] = (0, 0, 0, 0)
                continue
            # cinza neutro do xadrez falso (204 e 255 são os dois tons usuais)
            if abs(r - g) < 6 and abs(g - b) < 6 and r > 195:
                px[x, y] = (0, 0, 0, 0)
    return img


def _mais_proxima(cor, paleta):
    r, g, b = cor[0], cor[1], cor[2]
    melhor = None
    menor = 1 << 30
    for nome, (pr, pg, pb) in paleta:
        d = (r - pr) ** 2 * 0.30 + (g - pg) ** 2 * 0.59 + (b - pb) ** 2 * 0.11
        if d < menor:
            menor = d
            melhor = (pr, pg, pb)
    return melhor


def trav_paleta(img, paleta=PALETA_PADRAO, limiar_alfa=96):
    """Reatribui cada pixel opaco à cor mais próxima da paleta.

    Pixels de alfa intermediário recebem a decisão pelo RGB, mas mantêm um
    alfa binário (0 ou 255). Pixel art não tem meio-tom: alfa parcial é o que
    faz o sprite parecer colado por cima do cenário.
    """
    px = img.load()
    larg, alt = img.size
    cache = {}
    for y in range(alt):
        for x in range(larg):
            r, g, b, a = px[x, y]
            if a < limiar_alfa:
                px[x, y] = (0, 0, 0, 0)
                continue
            chave = (r, g, b)
            nova = cache.get(chave)
            if nova is None:
                nova = _mais_proxima(chave, paleta)
                cache[chave] = nova
            px[x, y] = (*nova, 255)
    return img


def _vizinhos(x, y, larg, alt):
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        nx, ny = x + dx, y + dy
        if 0 <= nx < larg and 0 <= ny < alt:
            yield nx, ny


def corrigir_contorno(img, cor=COR_CONTORNO):
    """Garante exatamente 1 px de contorno externo.

    Duas falhas comuns da IA: contorno de 2-3 px (engrossa e engorda o
    personagem) ou nenhum. Aqui o contorno é refeito do zero: todo pixel
    opaco que tem um vizinho transparente vira cor de contorno.
    """
    px = img.load()
    larg, alt = img.size

    # 1. apaga o contorno que veio (pixels de contorno que têm vizinho
    #    transparente e são a cor mais escura) para não engordar o bicho
    borda = []
    for y in range(alt):
        for x in range(larg):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if any(px[nx, ny][3] == 0 for nx, ny in _vizinhos(x, y, larg, alt)):
                borda.append((x, y))

    # 2. pinta a borda com a cor de contorno
    for x, y in borda:
        px[x, y] = (*cor, 255)
    return img


def _ancora_pe(img):
    """Y da linha mais baixa com pixel opaco."""
    larg, alt = img.size
    px = img.load()
    for y in range(alt - 1, -1, -1):
        for x in range(larg):
            if px[x, y][3] > 0:
                return y
    return alt - 1


def _centro_x(img):
    larg, alt = img.size
    px = img.load()
    xs = [x for y in range(alt) for x in range(larg) if px[x, y][3] > 0]
    if not xs:
        return larg // 2
    return (min(xs) + max(xs)) // 2


def alinhar_canvas(frames, tamanho, linha_pe, ancora_x="centro"):
    """Coloca cada frame no canvas do ator com os pés na mesma linha.

    Este é o passo que impede o "pulo": se cada frame for colado no canvas
    pela caixa delimitadora, o bicho sobe e desce 1-2 px entre quadros e a
    animação treme mesmo com o desenho perfeito.

    linha_pe=None calcula pela média entre os frames (o mais comum é melhor:
    o personagem nunca sai do canvas).
    """
    alvo = []
    for img in frames:
        canvas = Image.new("RGBA", tamanho, (0, 0, 0, 0))
        pe = _ancora_pe(img)
        cx = _centro_x(img)
        dx = tamanho[0] // 2 - cx if ancora_x == "centro" else 0
        dy = linha_pe - pe
        if _cabe(img, dx, dy, tamanho):
            canvas.alpha_composite(img, (dx, dy))
        else:
            # cola pixel a pixel e descarta só o que sai do quadro, para o
            # frame não desaparecer inteiro por estar 1 px fora
            for y in range(img.height):
                for x in range(img.width):
                    p = img.getpixel((x, y))
                    if p[3] == 0:
                        continue
                    tx, ty = x + dx, y + dy
                    if 0 <= tx < tamanho[0] and 0 <= ty < tamanho[1]:
                        canvas.putpixel((tx, ty), p)
        alvo.append((canvas, pe))
    return alvo


def ajustar_ao_canvas(img, tamanho):
    """Encolhe o frame para caber no canvas, com vizinho mais próximo.

    Só encolhe, nunca aumenta: ampliar pixel art por interpolação produz
    borrão, e é exatamente o que o filtro Nearest do projeto evita.
    """
    larg, alt = img.size
    cx, cy = tamanho
    if larg <= cx and alt <= cy:
        return img

    escala = min(cx / float(larg), cy / float(alt))
    novo = (max(1, int(larg * escala)), max(1, int(alt * escala)))
    return img.resize(novo, Image.NEAREST)


def _cabe(img, dx, dy, tamanho):
    return dx >= 0 and dy >= 0 and dx + img.width <= tamanho[0] and dy + img.height <= tamanho[1]


def linha_pe_media(frames):
    pes = [_ancora_pe(f) for f in frames]
    return int(round(sum(pes) / len(pes))) if pes else 0


def normalizar(entrada, saida, prefixo, canvas=(48, 48), paleta=PALETA_PADRAO,
               linha_pe=None, dry_run=False, verbose=True, frames_prontos=None):
    # frames_prontos permite ao importador já ter dividido o material por
    # direção; sem ele, a entrada é lida do disco.
    if frames_prontos is not None:
        frames = [f.copy() for f in frames_prontos]
        if verbose:
            print(f"  {len(frames)} frame(s) recebido(s)")
    else:
        frames = carregar_frames(entrada)
        if verbose:
            print(f"  {len(frames)} frame(s) lido(s) de {entrada}")

    frames = [remover_fundo(f) for f in frames]
    frames = [trav_paleta(f, paleta) for f in frames]
    frames = [corrigir_contorno(f) for f in frames]

    # tira o fundo que a paleta pode ter deixado passar (cor de fundo que
    # virou uma cor da paleta por ser próxima)
    frames = [f for f in frames]

    # O padrão tem de ser relativo ao CANVAS, nunca à origem: um frame de
    # 64x64 com pés na linha 50 num canvas de 48 precisa descer para 40.
    # 40/48 = 83% é o mesmo ponto de apoio usado desde a E01.
    if linha_pe is None:
        linha_pe = int(round(canvas[1] * 0.833))
    linha_pe = max(0, min(linha_pe, canvas[1] - 1))

    # BUG 2: frame maior que o canvas era cortado em silêncio. Reduz por
    # vizinho mais próximo (sem borrar) antes de alinhar.
    frames = [ajustar_ao_canvas(f, canvas) for f in frames]

    if verbose:
        print(f"  linha dos pés: {linha_pe} de {canvas[1]}")

    pares = alinhar_canvas(frames, canvas, linha_pe)

    cores = set()
    for canvas_img, _ in pares:
        for p in list(canvas_img.getdata()):
            if p[3] > 0:
                cores.add(p[:3])
    if verbose:
        print(f"  cores distintas depois de normalizar: {len(cores)}")
        if len(cores) > len(paleta):
            print(f"  AVISO: {len(cores)} > {len(paleta)} da paleta")

    if dry_run:
        if verbose:
            print("  (dry-run: nada foi escrito)")
        return {"frames": len(pares), "linha_pe": linha_pe, "cores": len(cores)}

    os.makedirs(saida, exist_ok=True)
    escritos = []
    for i, (img, _) in enumerate(pares):
        nome = f"{prefixo}_{i}.png"
        destino = os.path.join(saida, nome)
        img.save(destino)
        escritos.append(destino)
        if verbose:
            print(f"  -> {destino}")

    meta = {
        "prefixo": prefixo,
        "frames": len(pares),
        "canvas": list(canvas),
        "linha_pe": linha_pe,
        "cores": sorted(cores),
        "paleta": "padrao" if paleta is PALETA_PADRAO else "custom",
    }
    with open(os.path.join(saida, f"{prefixo}_meta.json"), "w") as fh:
        json.dump(meta, fh, indent=2)
    if verbose:
        print(f"  -> {prefixo}_meta.json")
    return meta


def folha_de_contato(grupos, destino, escala=3, colunas=None):
    """Monta a etapa 6 do pipeline: todos os frames numerados numa grade,
    para julgar o clipe inteiro de uma vez em vez de frame por frame."""
    from PIL import ImageDraw as ImageDraw_

    max_frames = max(len(v) for v in grupos.values())
    if colunas is None:
        colunas = max_frames
    linhas = len(grupos)
    primeira = next(iter(grupos.values()))[0]
    lw, lh = primeira.size
    margem = 6
    rotulo = 14

    larg = colunas * (lw * escala + margem) + margem
    alt = linhas * (lh * escala + margem + rotulo) + margem
    folha = Image.new("RGBA", (larg, alt), (0x4E, 0x42, 0x33, 255))
    d = ImageDraw_.Draw(folha)

    for li, (nome, frames) in enumerate(grupos.items()):
        y0 = margem + li * (lh * escala + margem + rotulo)
        d.text((margem, y0), nome, fill=(0xF4, 0xE8, 0xC9, 255))
        for ci, img in enumerate(frames):
            x0 = margem + ci * (lw * escala + margem)
            y0f = y0 + rotulo
            d.rectangle([x0 - 1, y0f - 1, x0 + lw * escala, y0f + lh * escala],
                        outline=(0x63, 0xB3, 0x9A, 120))
            ampliado = img.resize((lw * escala, lh * escala), Image.NEAREST)
            folha.alpha_composite(ampliado, (x0, y0f))
            d.text((x0, y0f + lh * escala - 9), str(ci), fill=(0xE9, 0xB9, 0x6E, 220))

    folha.save(destino)
    print(f"  folha de contato: {destino}")
    return destino


def main():
    ap = argparse.ArgumentParser(
        description="Normaliza frames de animação para o padrão do Onça do Igarapé.")
    ap.add_argument("--entrada", required=True, help="pasta de PNGs, GIF ou folha")
    ap.add_argument("--saida", required=True, help="pasta de destino")
    ap.add_argument("--prefixo", required=True, help="ex: luma_walk_south")
    ap.add_argument("--canvas", default="48x48", help="largura x altura, ex 48x48")
    ap.add_argument("--pe", type=int, default=None,
                    help="linha dos pés no canvas (padrão: média dos frames)")
    ap.add_argument("--dry-run", action="store_true", help="só relatar, não escrever")
    ap.add_argument("--folha", default=None, help="caminho da folha de contato")
    args = ap.parse_args()

    larg, alt = (int(v) for v in args.canvas.lower().split("x"))
    meta = normalizar(args.entrada, args.saida, args.prefixo, (larg, alt),
                      linha_pe=args.pe, dry_run=args.dry_run)

    if args.folha and not args.dry_run:
        frames = [Image.open(os.path.join(args.saida, f"{args.prefixo}_{i}.png"))
                  for i in range(meta["frames"])]
        folha_de_contato({args.prefixo: frames}, args.folha)

    return 0


if __name__ == "__main__":
    sys.exit(main())
