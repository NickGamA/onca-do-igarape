"""Normaliza as animacoes da Luma para o padrao do projeto.

O que faz, para todo frame:
  1. Reduz de 68x68 para 48x48 com NEAREST (o canvas do jogo).
  2. Trava a paleta nas 12 cores do projeto. O PixelLab devolve o pelo em
     #B7873F (o tom de SOMBRA) porque ignora o ambar claro da paleta; aqui
     esse tom vira #E9B96E, o ambar de pelo do TDE1.
  3. Alinha os pes: encontra a linha mais baixa do corpo e encosta numa
     linha fixa, para o sprite nao "flutuar" entre frames.
  4. Grava em assets/sprites/luma/anim_norm/<acao>/<direcao>/.

Uso: python3 scripts/tools/normalizar_animacoes.py
"""
import glob
import os
import shutil
import sys

from PIL import Image

RAIZ = os.path.abspath(os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", ".."))
ORIG = os.path.join(RAIZ, "assets", "sprites", "luma", "anim")
DEST = os.path.join(RAIZ, "assets", "sprites", "luma", "anim_norm")
TAM = 48
LINHA_PES = 44          # y onde a pata encosta

# 12 cores do TDE1
PALETA = [
    (0x10, 0x1D, 0x24), (0xF4, 0xE8, 0xC9), (0x0E, 0x57, 0x63),
    (0x63, 0xB3, 0x9A), (0xE9, 0xB9, 0x6E), (0xF8, 0x78, 0x63),
    (0x08, 0x14, 0x1A), (0xC9, 0xBF, 0xA6), (0x0A, 0x3D, 0x46),
    (0x3E, 0x7E, 0x72), (0xB8, 0x87, 0x3F), (0xC2, 0x4E, 0x3C),
]

# remapeamento direto: o que o PixelLab mandou -> o que o projeto quer.
# #B7873F (pelo escuro) -> #E9B96E (ambar de pelo): e a correcao de rampa.
REMAP = {
    (0xB7, 0x87, 0x3F): (0xE9, 0xB9, 0x6E),
    (0x78, 0x4D, 0x38): (0xB8, 0x87, 0x3F),
    (0x22, 0x22, 0x24): (0x10, 0x1D, 0x24),
    (0x0A, 0x17, 0x1D): (0x10, 0x1D, 0x24),
    (0xD8, 0xCF, 0xB2): (0xF4, 0xE8, 0xC9),
}


def perto(cor):
    """Cor mais proxima da paleta (distancia euclidiana)."""
    melhor, dm = PALETA[0], 1e9
    for p in PALETA:
        d = sum((a - b) ** 2 for a, b in zip(cor[:3], p))
        if d < dm:
            dm, melhor = d, p
    return melhor


def tratar(caminho):
    im = Image.open(caminho).convert("RGBA")
    px = im.load()
    # 1. paleta
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a < 128:
                px[x, y] = (0, 0, 0, 0)
                continue
            alvo = REMAP.get((r, g, b))
            if alvo is None:
                alvo = perto((r, g, b))
            px[x, y] = (alvo[0], alvo[1], alvo[2], 255)

    # 2. reduz para o canvas do jogo
    im = im.resize((TAM, TAM), Image.NEAREST)

    # 3. alinha os pes na LINHA_PES
    caixa = im.getbbox()
    if caixa:
        desloc = LINHA_PES - caixa[3]
        if desloc:
            movido = Image.new("RGBA", (TAM, TAM), (0, 0, 0, 0))
            movido.paste(im, (0, desloc), im)
            im = movido
    return im


def main():
    if os.path.isdir(DEST):
        shutil.rmtree(DEST)
    total = 0
    for pasta in sorted(glob.glob(os.path.join(ORIG, "*", "*"))):
        acao = os.path.basename(os.path.dirname(pasta))
        direcao = os.path.basename(pasta)
        saida = os.path.join(DEST, acao, direcao)
        os.makedirs(saida, exist_ok=True)
        frames = sorted(glob.glob(os.path.join(pasta, "*.png")))
        for i, f in enumerate(frames):
            tratar(f).save(os.path.join(saida, f"{acao}_{direcao}_{i:02d}.png"))
            total += 1
        print(f"  {acao}/{direcao}: {len(frames)}")
    print(f"total: {total} frames em {DEST}")


if __name__ == "__main__":
    main()
