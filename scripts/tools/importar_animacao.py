"""
Fluxo completo de importação de animação do Onça do Igarapé.

Une as etapas 4, 5, 7 e 8 do pipeline num comando:
  normaliza (paleta + contorno + pés) -> nomeia -> monta o sprite_frames.tres
  -> roda a bateria de testes

Uso, a partir da raiz do projeto (projects/onca-do-igarape):

  # 1. ver o que vai acontecer, sem escrever nada
  python3 scripts/tools/importar_animacao.py --ator luma --estado walk \\
      --entrada ~/Downloads/pixellab_walk --dry-run

  # 2. importar de verdade
  python3 scripts/tools/importar_animacao.py --ator luma --estado walk \\
      --entrada ~/Downloads/pixellab_walk

  # 3. importar sem rodar os testes
  python3 scripts/tools/importar_animacao.py --ator luma --estado walk \\
      --entrada ~/Downloads/pixellab_walk --sem-testes

A entrada pode ser: uma pasta de PNGs, um GIF, ou uma folha horizontal
(o formato que o PixelLab devolve). Ver --ajuda.

O script NÃO sobrescreve direção que já existe sem --forcar. É proteção:
se o PixelLab devolver 4 direções e só a Sul estiver boa, você importa Sul,
aprova no F5, e só depois importa as outras três.
"""
import argparse
import os
import shutil
import subprocess
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.abspath(os.path.join(AQUI, "..", ".."))
sys.path.insert(0, AQUI)

import normalizar_frames as norm          # noqa: E402
import montar_sprite_frames as montar     # noqa: E402

# Canvas por ator, do inventário (aba "Inventário" da planilha).
CANVAS_POR_ATOR = {
    "luma": (48, 48),
    "sentinela": (32, 32),
    "sucuri": (96, 96),
    "cardume": (48, 48),
    "colosso": (160, 128),
}

DIRECOES = ["south", "north", "east", "west"]


def direcoes_da_entrada(entrada):
    """Descobre quantos frames vieram e divide em direções.

    PixelLab devolve uma pasta com os frames da direção pedida, ou um arquivo
    por direção. Quando vem um único bloco e o usuário informou --direcoes 4,
    os frames são divididos em partes iguais — que é a ordem em que o PixelLab
    exporta (south, west, east, north).
    """
    return norm.carregar_frames(entrada)


def main():
    ap = argparse.ArgumentParser(
        description="Importa uma animação gerada por IA para o projeto.")
    ap.add_argument("--ator", required=True, help="luma, sentinela, sucuri...")
    ap.add_argument("--estado", required=True,
                    help="idle, walk, run, claw, bite, dodge, camouflage, swim, hurt, death")
    ap.add_argument("--entrada", required=True,
                    help="pasta de PNGs, GIF ou folha horizontal")
    ap.add_argument("--direcoes", type=int, default=1, choices=[1, 2, 4, 8],
                    help="quantas direções vieram no material (padrão 1)")
    ap.add_argument("--direcao", default="south",
                    help="qual direção este material representa, se --direcoes 1")
    ap.add_argument("--pe", type=int, default=None,
                    help="linha dos pés no canvas (padrão: 83%% da altura)")
    ap.add_argument("--forcar", action="store_true",
                    help="sobrescreve frames que já existem")
    ap.add_argument("--sem-testes", action="store_true",
                    help="não roda a bateria no fim")
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()

    canvas = CANVAS_POR_ATOR.get(args.ator)
    if canvas is None:
        print(f"ERRO: ator desconhecido '{args.ator}'. Opções: {', '.join(CANVAS_POR_ATOR)}")
        return 1

    pasta_sprites = os.path.join(RAIZ, "assets", "sprites", args.ator)
    if not os.path.isdir(pasta_sprites):
        os.makedirs(pasta_sprites, exist_ok=True)
        print(f"  criada a pasta {pasta_sprites}")

    frames = direcoes_da_entrada(args.entrada)
    if not frames:
        print("ERRO: nenhum frame lido da entrada")
        return 1
    print(f"  {len(frames)} frame(s) brutos")

    # ---- dividir em direções
    if args.direcoes == 1:
        direcoes = {args.direcao: frames}
    else:
        if len(frames) % args.direcoes != 0:
            print(f"ERRO: {len(frames)} frames não dividem em {args.direcoes} direções")
            return 1
        por_dir = len(frames) // args.direcoes
        ordem = ["south", "west", "east", "north"] if args.direcoes == 4 else \
                ["south", "south-west", "west", "north-west", "north", "north-east",
                 "east", "south-east"]
        direcoes = {}
        for i in range(args.direcoes):
            nome = ordem[i] if i < len(ordem) else f"dir{i}"
            if "-" in nome:
                nome = nome.replace("-", "")
            direcoes[nome] = frames[i * por_dir:(i + 1) * por_dir]

    # ---- normalizar + escrever
    escritos_total = 0
    for direcao, lista in direcoes.items():
        if direcao not in DIRECOES:
            print(f"  AVISO: direção '{direcao}' não é uma das 4 do projeto, pulando")
            continue

        existentes = [f for f in os.listdir(pasta_sprites)
                      if f.startswith(f"{args.ator}_{args.estado}_{direcao}") and f.endswith(".png")]
        if existentes and not args.forcar:
            print(f"  PULADO {direcao}: já existem {len(existentes)} frame(s). Use --forcar.")
            continue

        # limpa os antigos só se for sobrescrever
        if existentes and args.forcar:
            for f in existentes:
                os.remove(os.path.join(pasta_sprites, f))
            print(f"  {direcao}: {len(existentes)} frame(s) antigos removidos")

        prefixo = f"{args.ator}_{args.estado}_{direcao}"
        print(f"  normalizando {direcao} ({len(lista)} frame(s))")
        meta = norm.normalizar(
            None, pasta_sprites, prefixo, canvas=canvas, linha_pe=args.pe,
            dry_run=args.dry_run, verbose=True, frames_prontos=lista)
        escritos_total += meta.get("frames", 0)

        if not args.dry_run:
            # folha de contato para revisão — etapa 6 do pipeline
            caminho_folha = os.path.join(RAIZ, "assets", "sprites", args.ator,
                                         f"_contato_{prefixo}.png")
            frames_norm = [norm.Image.open(os.path.join(pasta_sprites, f"{prefixo}_{i}.png"))
                           for i in range(meta["frames"])]
            norm.folha_de_contato({prefixo: frames_norm}, caminho_folha)
            print(f"  revisar: {caminho_folha}")

    if args.dry_run:
        print("\n  (dry-run) nada foi escrito.")
        return 0

    if escritos_total == 0:
        print("\n  nada foi escrito.")
        return 0

    # ---- etapa 8: sprite_frames.tres
    saida_tres = os.path.join(pasta_sprites, "sprite_frames.tres")
    animacoes, _ = montar.descobrir(pasta_sprites, args.ator)
    with open(saida_tres, "w") as fh:
        fh.write(montar.gerar_tres(animacoes))
    print(f"  -> {saida_tres} ({len(animacoes)} animações)")

    # ---- testes
    if not args.sem_testes:
        print("\n  rodando a bateria de testes...")
        r = subprocess.run([os.path.join(RAIZ, "tests", "rodar_todos.sh")],
                           cwd=RAIZ, capture_output=True, text=True)
        saida = r.stdout.strip().splitlines()
        for linha in saida[-9:]:
            print("   ", linha)
        if r.returncode != 0:
            print("\n  ATENÇÃO: a bateria falhou. O import pode ter quebrado algo.")

    print("\n  Abra o Godot e aperte F5 para ver no jogo.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
