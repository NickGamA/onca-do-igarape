"""
Etapa 8 do pipeline: descobre os PNGs de um ator e escreve o sprite_frames.tres.

Por que um script e não a mão: cada clipe do inventário tem 4 a 8 frames em 4
direções. Colocar 453 frames no editor, um por um, é onde um projeto morre. Aqui
a convenção de nome manda: o script lê o que existe na pasta e monta o recurso.

Convenção (a mesma desde a E01):
    {ator}_{estado}_{direcao}_{indice}.png
    luma_walk_south_0.png · sentinela_hurt_east_1.png

Uso:
  python3 scripts/montar_sprite_frames.py \\
      --pasta projects/onca-do-igarape/assets/sprites/luma \\
      --saida projects/onca-do-igarape/assets/sprites/luma/sprite_frames.tres \\
      --ator luma

  --dry-run  mostra o que seria escrito, sem tocar no arquivo
"""
import argparse
import os
import re
import sys

DIRECOES = ["south", "north", "east", "west"]

# Velocidade por estado, em fps. Vem da aba "Padrão de Estilo" da planilha:
# lento dá peso, rápido dá impacto. Nunca 30 fps em pixel art.
FPS_PADRAO = {
    "idle": 6.0,
    "walk": 9.0,
    "run": 12.0,
    "claw": 12.0,
    "bite": 10.0,
    "dodge": 14.0,
    "camouflage": 8.0,
    "swim": 9.0,
    "hurt": 12.0,
    "death": 8.0,
    "alert": 11.0,
    "attack": 12.0,
}

# Clipes que NÃO fecham em loop: morte e dano terminam no último frame.
SEM_LOOP = {"death", "hurt", "attack", "claw", "bite", "dodge"}

# Aceita DUAS formas de nome, porque as duas existem no projeto:
#   luma_idle_south.png      -> animação de um frame só (idle da E01)
#   luma_walk_south_0.png    -> frame 0 de uma sequência
# A primeira versão só aceitava a segunda e descartava os idle em silêncio.
PADRAO_NOME = re.compile(
    r"^(?P<ator>[a-z]+)_(?P<estado>[a-z]+)_(?P<direcao>south|north|east|west)"
    r"(?:_(?P<idx>\d+))?\.png$"
)


def descobrir(pasta, ator):
    """{estado+'_'+direcao: [(indice, caminho_res)]}"""
    animacoes = {}
    ignorar = set()
    for nome in sorted(os.listdir(pasta)):
        if not nome.endswith(".png") or nome.endswith(".import"):
            continue
        m = PADRAO_NOME.match(nome)
        if not m:
            ignorar.add(nome)
            continue
        if m.group("ator") != ator:
            ignorar.add(nome)
            continue
        chave = "%s_%s" % (m.group("estado"), m.group("direcao"))
        indice = int(m.group("idx")) if m.group("idx") is not None else 0
        animacoes.setdefault(chave, []).append(
            (indice, "res://" + os.path.relpath(
                os.path.join(pasta, nome), _raiz_do_projeto(pasta)).replace(os.sep, "/"))
        )
    for chave in animacoes:
        animacoes[chave].sort()
    return animacoes, ignorar


def _raiz_do_projeto(pasta):
    """Sobe até achar project.godot."""
    atual = os.path.abspath(pasta)
    for _ in range(8):
        if os.path.exists(os.path.join(atual, "project.godot")):
            return atual
        atual = os.path.dirname(atual)
    return os.path.abspath(os.path.join(pasta, ".."))


def gerar_tres(animacoes, ordem_direcoes=DIRECOES):
    """Monta o texto do .tres. Ids de ext_resource precisam ser únicos e
    estáveis — uso um contador na ordem em que as texturas aparecem."""
    texturas = []
    ids = {}
    for chave in animacoes:
        for _, caminho in animacoes[chave]:
            if caminho not in ids:
                ids[caminho] = len(texturas) + 1
                texturas.append(caminho)

    linhas = []
    total = len(texturas) + 1
    linhas.append('[gd_resource type="SpriteFrames" load_steps=%d format=3]' % total)
    linhas.append("")
    for caminho in texturas:
        linhas.append('[ext_resource type="Texture2D" path="%s" id="%d_tex"]'
                      % (caminho, ids[caminho]))
    linhas.append("")
    linhas.append("[resource]")
    linhas.append("animations = [")

    # ordem estável: estado alfabético, depois direção na ordem canônica
    def chave_ordem(c):
        estado, direcao = c.rsplit("_", 1)
        return (estado, ordem_direcoes.index(direcao) if direcao in ordem_direcoes else 99)

    blocos = []
    for chave in sorted(animacoes, key=chave_ordem):
        estado = chave.rsplit("_", 1)[0]
        fps = FPS_PADRAO.get(estado, 10.0)
        loop = "false" if estado in SEM_LOOP else "true"

        frames = []
        for _, caminho in animacoes[chave]:
            frames.append('{\n"duration": 1.0,\n"texture": ExtResource("%d_tex")\n}'
                          % ids[caminho])
        blocos.append('{\n"frames": [%s],\n"loop": %s,\n"name": &"%s",\n"speed": %s\n}'
                      % (", ".join(frames), loop, chave, _fmt(fps)))

    linhas.append(", ".join(blocos))
    linhas.append("]")
    return "\n".join(linhas) + "\n"


def _fmt(v):
    return ("%.1f" % v) if isinstance(v, float) else str(v)


def main():
    ap = argparse.ArgumentParser(description="Monta o sprite_frames.tres a partir dos PNGs.")
    ap.add_argument("--pasta", required=True, help="pasta com os PNGs do ator")
    ap.add_argument("--saida", required=True, help="caminho do sprite_frames.tres")
    ap.add_argument("--ator", required=True, help="prefixo do ator, ex: luma")
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()

    animacoes, ignorar = descobrir(args.pasta, args.ator)

    if not animacoes:
        print("ERRO: nenhum PNG no padrão {ator}_{estado}_{direcao}_{n}.png em", args.pasta)
        return 1

    total_frames = sum(len(v) for v in animacoes.values())
    print(f"  {len(animacoes)} animação(ões), {total_frames} frame(s)")
    for chave in sorted(animacoes):
        print(f"    {chave:<22} {len(animacoes[chave])} frame(s)")
    if ignorar:
        print(f"  ignorados ({len(ignorar)}): {', '.join(sorted(ignorar)[:6])}")

    texto = gerar_tres(animacoes)

    if args.dry_run:
        print("  (dry-run) primeiras linhas que seriam escritas:")
        print("\n".join(texto.splitlines()[:8]))
        return 0

    with open(args.saida, "w") as fh:
        fh.write(texto)
    print(f"  -> {args.saida}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
