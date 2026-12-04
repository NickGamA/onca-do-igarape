"""Monta o sprite_frames.tres da Luma com as 7 animacoes x 4 direcoes.

O jogo usa 4 direcoes (south, north, east, west) e o mapa REAL de direcoes
do PixelLab nao segue a documentacao: img0=Leste, img1=Oeste, img2=Norte,
img3=Sul. Confirmado olhando os frames, nao a API.

Uso: python3 scripts/tools/montar_animacoes_luma.py
"""
import glob
import os

RAIZ = os.path.abspath(os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", ".."))
BASE = os.path.join(RAIZ, "assets", "sprites", "luma", "anim_norm")
DESTINO = os.path.join(RAIZ, "assets", "sprites", "luma", "sprite_frames_anim.tres")

DIRECOES = ["south", "north", "east", "west"]
ACOES = ["idle", "walk", "ataque_rapido", "ataque_pesado",
         "camuflagem", "nado", "esquiva"]

# nome da animacao no jogo -> (acao, fps)
NOME_ANIM = {
    "idle": {"sul": "idle_sul", "norte": "idle_norte",
             "leste": "idle_leste", "oeste": "idle_oeste"},
    "walk": {"sul": "walk_sul", "norte": "walk_norte",
             "leste": "walk_leste", "oeste": "walk_oeste"},
}
# luma.gd monta "%%s_%%s" com a direcao em INGLES (idle_south).
MAP_DIR = {"south": "south", "north": "north", "east": "east", "west": "west"}


def fps_de(acao):
    if acao in ("idle",):
        return 8.0
    if acao in ("walk", "nado"):
        return 10.0
    if acao in ("esquiva",):
        return 12.0
    return 12.0


def main():
    linhas = ['[gd_resource type="SpriteFrames" load_steps=%d format=3]', '']
    entradas = []

    for acao in ACOES:
        for d in DIRECOES:
            pasta = os.path.join(BASE, acao, d)
            frames = sorted(glob.glob(os.path.join(pasta, "*.png")))
            if not frames:
                print(f"  AVISO: sem frames em {acao}/{d}")
                continue
            entradas.append((acao, d, frames))

    # load_steps = recursos + 1
    linhas[0] = linhas[0] % (len(entradas) + 1)

    # ext_resource por frame
    ids = {}
    for acao, d, frames in entradas:
        for i, f in enumerate(frames):
            rid = f"{acao}_{d}_{i:02d}"
            rel = os.path.relpath(f, RAIZ).replace(os.sep, "/")
            linhas.append(f'[ext_resource type="Texture2D" path="res://{rel}" id="{rid}"]')
            ids[(acao, d, i)] = rid
    linhas.append("")

    # animations
    linhas.append("[resource]")
    linhas.append("animations = [")
    for acao, d, frames in entradas:
        nome = f"{acao}_{MAP_DIR[d]}"
        fps = fps_de(acao)
        linhas.append("{")
        linhas.append('"frames": [')
        for i in range(len(frames)):
            linhas.append('{"duration": 1.0, "texture": ExtResource("%s")},' % ids[(acao, d, i)])
        linhas.append("],")
        linhas.append('"loop": %s,' % ("true" if acao in ("idle", "walk", "nado") else "false"))
        linhas.append('"name": &"%s",' % nome)
        linhas.append('"speed": %.1f' % fps)
        linhas.append("},")
    linhas.append("]")
    linhas.append("")

    with open(DESTINO, "w") as fh:
        fh.write("\n".join(linhas))
    print(f"escrito {DESTINO}")
    print(f"animacoes: {len(entradas)} (7 acoes x 4 direcoes)")


if __name__ == "__main__":
    main()
