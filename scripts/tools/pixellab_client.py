"""
Cliente mínimo da API do PixelLab para o Onça do Igarapé.

Cobre só o que o projeto precisa: criar o personagem com 4 direções e animar
uma direção a partir de um frame. Não é um SDK — é o que cabe entre a conta da
Helen e o normalizador de frames.

A chave fica em .secrets/pixellab.env, fora do versionamento.

Uso:
  python3 scripts/tools/pixellab_client.py --saldo
  python3 scripts/tools/pixellab_client.py --criar-personagem "onca jovem..." --nome luma
  python3 scripts/tools/pixellab_client.py --animar <character_id> idle --direcoes south
"""
import argparse
import base64
import io
import json
import os
import sys
import time

import requests

API = "https://api.pixellab.ai/v2"

# As 12 cores do projeto. Enviar isto como target_palette faz o modelo gerar
# JÁ dentro da paleta, em vez de eu corrigir depois por aproximação — a
# diferença entre "cinza-esverdeado" e "folha nova" aparece no contorno e na
# mancha da pelagem.
PALETA_PROJETO = [
    "#101D24", "#F4E8C9", "#0E5763", "#63B39A", "#E9B96E", "#F87863",
    "#08141A", "#C9BFA6", "#0A3D46", "#3E7E72", "#B8873F", "#C24E3C",
]
RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
ENV = os.path.abspath(os.path.join(RAIZ, "..", "..", ".secrets", "pixellab.env"))


def chave():
    """Lê a chave do .secrets. Nunca de argumento de linha de comando, que
    fica no histórico do shell."""
    k = os.environ.get("PIXELLAB_API_KEY")
    if k:
        return k.strip()
    if os.path.exists(ENV):
        for linha in open(ENV):
            linha = linha.strip()
            if linha.startswith("PIXELLAB_API_KEY="):
                return linha.split("=", 1)[1].strip()
    raise SystemExit(
        "ERRO: chave não encontrada. Crie .secrets/pixellab.env com:\n"
        "PIXELLAB_API_KEY=sua_chave"
    )


def _headers():
    return {"Authorization": "Bearer %s" % chave(),
            "Content-Type": "application/json"}


def saldo():
    r = requests.get(f"{API}/balance", headers=_headers(), timeout=30)
    r.raise_for_status()
    return r.json()


def _b64_png(caminho_ou_pil):
    """Converte caminho ou PIL.Image em base64 PNG, que é o que a API aceita."""
    if isinstance(caminho_ou_pil, str):
        with open(caminho_ou_pil, "rb") as fh:
            dados = fh.read()
    else:
        buf = io.BytesIO()
        caminho_ou_pil.save(buf, format="PNG")
        dados = buf.getvalue()
    return base64.b64encode(dados).decode("ascii")


def _png_bytes(b64):
    """base64 pode vir com prefixo data:; devolve PIL.Image."""
    from PIL import Image
    if "," in b64[:60]:
        b64 = b64.split(",", 1)[1]
    return Image.open(io.BytesIO(base64.b64decode(b64))).convert("RGBA")


def aguardar(job_id, intervalo=5, maximo=420, verbose=True):
    """Poll do job. A API leva de 30 s a 3 min; 7 min é o teto de paciência."""
    inicio = time.time()
    while time.time() - inicio < maximo:
        r = requests.get(f"{API}/background-jobs/{job_id}",
                         headers=_headers(), timeout=30)
        r.raise_for_status()
        d = r.json()
        status = d.get("status")
        if verbose:
            print(f"    [{int(time.time() - inicio):3d}s] {status}")
        if status == "completed":
            return d
        if status in ("failed", "error"):
            raise SystemExit(f"job falhou: {json.dumps(d)[:600]}")
        time.sleep(intervalo)
    raise SystemExit(f"tempo esgotado esperando o job {job_id}")


def criar_personagem(descricao, nome, direcoes=4, tamanho=48,
                     referencia=None, seed=None, paleta_img=None,
                     template="lion", verbose=True):
    """create-character-v3: devolve um character_id com as direções.

    Custa 1 geração no modo standard (qualquer tamanho).
    """
    # Endpoint escolhido depois de testar: o create-character-v3 RECUSA
    # target_palette (erro 422 "extra_forbidden"), e a paleta na origem é o
    # controle que mais importa. O with-8-directions em modo standard custa
    # 1 geração, aceita paleta e desenha as 8 rotações; eu fico com as 4 que
    # o jogo usa. A documentação diz "8 directions", mas o custo standard é 1.
    body = {
        "description": descricao,
        "image_size": {"width": tamanho, "height": tamanho},
        "mode": "standard",
        "template_id": template,
        "view": "low top-down",
        "outline": "single color black outline",
        "shading": "detailed shading",
        "detail": "medium detail",
        # target_palette só funciona em mode='pro' (a API recusa com 422).
        # No standard, o equivalente é mandar uma imagem de paleta e forçar
        # as cores dela — mesmo efeito, custo de 1 geração.
        "text_guidance_scale": 8.5,
    }
    if paleta_img:
        body["color_image"] = {"type": "base64", "base64": _b64_png(paleta_img)}
        body["force_colors"] = True
    if referencia:
        body["directions"] = {"south": {"type": "base64",
                                        "base64": _b64_png(referencia)}}
    if seed is not None:
        body["seed"] = seed

    r = requests.post(f"{API}/create-character-with-8-directions",
                      headers=_headers(), json=body, timeout=120)
    if r.status_code >= 400:
        raise SystemExit(f"HTTP {r.status_code}: {r.text[:800]}")
    d = r.json()
    if verbose:
        print("  job:", d.get("background_job_id"), "| uso:", d.get("usage"))
    return d


def animar(character_id, acao, direcao="south", frames=4, seed=None,
           sem_fundo=True, verbose=True):
    """characters/animations: anima uma direção de um personagem já criado."""
    body = {
        "action": acao,
        "frame_count": frames,
        "directions": [direcao],
    }
    if seed is not None:
        body["seed"] = seed
    if sem_fundo:
        body["no_background"] = True

    r = requests.post(f"{API}/characters/{character_id}/animations",
                      headers=_headers(), json=body, timeout=120)
    if r.status_code >= 400:
        raise SystemExit(f"HTTP {r.status_code}: {r.text[:800]}")
    d = r.json()
    if verbose:
        print("  job:", d.get("background_job_id"), "| uso:", d.get("usage"))
    return d


def baixar_frames(resposta, pasta):
    """Grava os frames da resposta como PNG numerados."""
    from PIL import Image
    os.makedirs(pasta, exist_ok=True)
    escritos = []

    imagens = _achar_imagens(resposta)
    for i, b64 in enumerate(imagens):
        img = _png_bytes(b64)
        caminho = os.path.join(pasta, f"frame_{i}.png")
        img.save(caminho)
        escritos.append(caminho)
    return escritos


def _achar_imagens(obj, achados=None):
    """A resposta aninha as imagens em lugares diferentes conforme o endpoint.
    Procura por qualquer string base64 longa que decodifique como PNG."""
    if achados is None:
        achados = []
    if isinstance(obj, dict):
        for k, v in obj.items():
            if k in ("images", "frames", "directions") and isinstance(v, (list, dict)):
                _achar_imagens(v, achados)
            elif isinstance(v, str) and len(v) > 200 and v[:6] in ("iVBORw", "data:i"):
                achados.append(v)
            elif isinstance(v, (dict, list)):
                _achar_imagens(v, achados)
    elif isinstance(obj, list):
        for v in obj:
            if isinstance(v, str) and len(v) > 200:
                achados.append(v)
            elif isinstance(v, (dict, list)):
                _achar_imagens(v, achados)
    return achados


def main():
    ap = argparse.ArgumentParser(description="Cliente PixelLab do Onça do Igarapé")
    ap.add_argument("--saldo", action="store_true", help="mostra crédito e plano")
    ap.add_argument("--criar-personagem", metavar="DESCRICAO")
    ap.add_argument("--nome", default="luma")
    ap.add_argument("--tamanho", type=int, default=48)
    ap.add_argument("--direcoes", type=int, default=4, choices=[4, 8])
    ap.add_argument("--animar", metavar="CHARACTER_ID")
    ap.add_argument("--acao", default="idle breathing")
    ap.add_argument("--direcao", default="south")
    ap.add_argument("--frames", type=int, default=4)
    ap.add_argument("--saida", default="tmp/pixellab_saida")
    args = ap.parse_args()

    if args.saldo:
        d = saldo()
        c = d.get("credits", {})
        s = d.get("subscription", {})
        print(f"  crédito: US$ {c.get('usd', 0):.2f}")
        print(f"  plano:   {s.get('status')} ({s.get('plan') or 'sem plano'})")
        print(f"  gerações: {s.get('generations', 0):.0f} de {s.get('total', 0):.0f}")
        return 0

    if args.criar_personagem:
        d = criar_personagem(args.criar_personagem, args.nome,
                             direcoes=args.direcoes, tamanho=args.tamanho)
        job = d.get("background_job_id") or d.get("id")
        if not job:
            print(json.dumps(d)[:800])
            return 1
        print("  aguardando...")
        final = aguardar(job)
        print("  resultado:", json.dumps(final.get("last_response", {}))[:400])
        return 0

    if args.animar:
        d = animar(args.animar, args.acao, direcao=args.direcao,
                   frames=args.frames)
        job = d.get("background_job_id") or d.get("id")
        print("  aguardando...")
        final = aguardar(job)
        escritos = baixar_frames(final.get("last_response", final), args.saida)
        print(f"  {len(escritos)} frame(s) em {args.saida}")
        return 0

    ap.print_help()
    return 0


if __name__ == "__main__":
    sys.exit(main())
