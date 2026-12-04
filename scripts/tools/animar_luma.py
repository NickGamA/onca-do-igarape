"""Anima a Luma no PixelLab: todas as direções do jogo, resumível.

O jogo usa 4 direções: south, north, east, west.

Custo medido: modo `template` = 1 geração por direção (68x68, abaixo do
limite de 100px que cobra por lote). Modo `v3` é mais caro e por isso só
é usado onde não existe template de quadrúpede equivalente.

Resumível: lê o que o personagem já tem antes de pedir, então rodar de novo
não paga duas vezes pela mesma direção.

Uso:
  python3 scripts/tools/animar_luma.py --plano      # o que falta, sem gastar
  python3 scripts/tools/animar_luma.py --rodar      # faz o que falta
  python3 scripts/tools/animar_luma.py --baixar     # rebaixa os frames
  python3 scripts/tools/animar_luma.py --status     # saldo
"""
import argparse
import json
import os
import sys
import time

import requests

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pixellab_client import API, _headers, saldo

CHAR = "5463ceff-b216-4f13-b06c-a8ae403bd2c8"
DIRECOES = ["south", "north", "east", "west"]
RAIZ = os.path.abspath(os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SAIDA = os.path.join(RAIZ, "assets", "sprites", "luma", "anim")

# Templates do esqueleto `lion`, devolvidos pela própria API no 422:
#   attack, drinking, eating, idle, idle-sitting, jump, jump-attack, sitting,
#   standing, walk-4-frames, walk-6-frames, walk-8-frames,
#   running-4-frames, running-6-frames, running-8-frames
#
# acao: (modo, template ou descricao, frames)
PLANO = {
    "idle": ("template", "idle", None),
    "walk": ("template", "walk-8-frames", None),
    "ataque_rapido": ("template", "attack", None),
    "ataque_pesado": ("template", "jump-attack", None),
    "camuflagem": ("template", "idle-sitting", None),
    # NAO existe template de natacao: e proprio da onca no igarape.
    "nado": ("v3", "swimming low across water, body stretched out and low at "
                   "the surface, four legs paddling in a steady alternating "
                   "rhythm, head and snout just above the waterline, tail "
                   "undulating behind like a rudder", 8),
    "esquiva": ("template", "jump", None),
}

AGUARDO_MAX = 600


def geracoes():
    return saldo()["subscription"]["generations"]


def ler_personagem():
    r = requests.get(f"{API}/characters/{CHAR}", headers=_headers(), timeout=30)
    r.raise_for_status()
    return r.json()


def _nome_acao(entrada):
    """A API guarda UMA entrada por direcao e, no modo template, o
    animation_type vira o nome do TEMPLATE ('walk-8-frames'), nao o
    animation_name que eu mandei. Sem este mapa, tudo de walk parecia
    'walk-8-frames' e o download dizia que nao existia."""
    # template: o nome do template vai em animation_type ('walk-8-frames')
    # v3: o meu animation_name vai em display_name ('nado') e animation_type
    #     fica 'custom-<descricao>'. Os dois campos precisam ser olhados.
    disp = entrada.get("display_name")
    if disp in PLANO:
        return disp
    t = entrada.get("animation_type")
    for acao, (modo, alvo, _f) in PLANO.items():
        if modo == "template" and alvo == t:
            return acao
    return t


def existentes(pessoa):
    feito = {}
    for a in pessoa.get("animations") or []:
        acao = _nome_acao(a)
        for dd in a.get("directions") or []:
            feito[(acao, dd.get("direction"))] = a
    return feito


def pedir(acao, direcoes):
    modo, alvo, frames = PLANO[acao]
    body = {
        "character_id": CHAR,
        "animation_name": acao,
        "directions": direcoes,
        "async_mode": True,
    }
    if modo == "template":
        body["mode"] = "template"
        body["template_animation_id"] = alvo
    else:
        body["mode"] = "v3"
        body["action_description"] = alvo
        body["frame_count"] = frames

    # 1 vaga de job concorrente no trial: espera em vez de falhar
    for tentativa in range(60):
        r = requests.post(f"{API}/animate-character", headers=_headers(),
                          json=body, timeout=180)
        if r.status_code < 400:
            d = r.json()
            return d.get("background_job_ids") or []
        if "concurrent job slots" in r.text:
            print(f"      sem vaga, aguardando… ({tentativa + 1})")
            time.sleep(20)
            continue
        raise SystemExit(f"HTTP {r.status_code}: {r.text[:800]}")
    raise SystemExit("nunca liberou vaga de job")


def esperar(job):
    inicio = time.time()
    while time.time() - inicio < AGUARDO_MAX:
        r = requests.get(f"{API}/background-jobs/{job}", headers=_headers(),
                         timeout=30)
        if r.status_code < 400:
            d = r.json()
            st = d.get("status")
            if st == "completed":
                return d
            if st in ("failed", "error"):
                raise SystemExit(f"job falhou: {json.dumps(d)[:500]}")
        time.sleep(8)
    raise SystemExit(f"tempo esgotado no job {job}")


def baixar(acao, pessoa, verboso=True):
    baixados = 0
    for a in pessoa.get("animations") or []:
        nome = _nome_acao(a)
        if nome != acao:
            continue
        for dd in a.get("directions") or []:
            d = dd.get("direction")
            pasta = os.path.join(SAIDA, acao, d)
            os.makedirs(pasta, exist_ok=True)
            for i, url in enumerate(dd.get("frames") or []):
                destino = os.path.join(pasta, f"{acao}_{d}_{i:02d}.png")
                if os.path.exists(destino) and os.path.getsize(destino) > 0:
                    baixados += 1
                    continue
                rr = requests.get(url, timeout=60)
                rr.raise_for_status()
                with open(destino, "wb") as fh:
                    fh.write(rr.content)
                baixados += 1
            if verboso:
                print(f"    {acao}/{d}: {len(dd.get('frames') or [])} frames")
    return baixados


def plano_faltando(pessoa):
    feito = existentes(pessoa)
    falta = {}
    for acao in PLANO:
        pendentes = [d for d in DIRECOES if (acao, d) not in feito]
        if pendentes:
            falta[acao] = pendentes
    return falta


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--plano", action="store_true")
    ap.add_argument("--rodar", action="store_true")
    ap.add_argument("--baixar", action="store_true")
    ap.add_argument("--status", action="store_true")
    ap.add_argument("--acao")
    a = ap.parse_args()

    if a.status:
        print(json.dumps(saldo(), indent=1))
        return

    pessoa = ler_personagem()
    falta = plano_faltando(pessoa)

    if a.plano:
        feito = existentes(pessoa)
        print(f"saldo: {geracoes():.0f} geracoes")
        for acao in PLANO:
            ok = [d for d in DIRECOES if (acao, d) in feito]
            pend = falta.get(acao, [])
            print(f"  {acao:15s} {PLANO[acao][0]:9s} prontas={ok} falta={pend}")
        total = sum(len(v) for v in falta.values())
        print(f"\nfaltam {total} direcoes -> {total} geracoes no modo template")
        return

    if a.baixar:
        total = 0
        for acao in PLANO:
            total += baixar(acao, pessoa)
        print(f"frames no disco: {total}")
        return

    if not a.rodar:
        raise SystemExit("use --plano, --rodar, --baixar ou --status")

    alvos = {a.acao: falta[a.acao]} if a.acao else falta
    if not alvos:
        print("nada a fazer: tudo ja esta na conta")
        return

    for acao, dirs in alvos.items():
        antes = geracoes()
        print(f"\n== {acao} ({PLANO[acao][0]}) em {dirs}")
        for d in dirs:
            jobs = pedir(acao, [d])
            print(f"    job {jobs}")
            for j in jobs:
                esperar(j)
            pessoa = ler_personagem()
            baixar(acao, pessoa)
        depois = geracoes()
        print(f"    custo de {acao}: {antes - depois:.0f} geracoes | restam {depois:.0f}")

    print("\n== resumo")
    for acao in PLANO:
        p = os.path.join(SAIDA, acao)
        q = len(os.listdir(p)) if os.path.isdir(p) else 0
        print(f"  {acao}: {q} direcoes")
    print(f"saldo final: {geracoes():.0f}")


if __name__ == "__main__":
    main()
