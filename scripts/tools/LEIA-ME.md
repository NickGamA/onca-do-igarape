# Importar animação gerada por IA — guia rápido

Ferramental das etapas 4, 5, 7 e 8 do pipeline de animação.
Planilha completa: `artifacts/onca-pipeline-animacoes.xlsx`.

---

## O comando único

Na pasta do projeto:

```sh
python3 scripts/tools/importar_animacao.py --ator luma --estado walk --entrada ~/Downloads/pixellab_walk
```

Ele faz, em ordem:

1. Lê os frames (pasta de PNGs, GIF ou folha horizontal)
2. Remove fundo branco e xadrez falso
3. Trava todos os pixels nas **12 cores** da paleta
4. Refaz o **contorno de 1 px**
5. Alinha os **pés na mesma linha** em todos os frames
6. Grava com o nome no padrão `luma_walk_south_0.png`
7. Monta uma **folha de contato** para você revisar
8. Reescreve o `sprite_frames.tres`
9. Roda a bateria de 126 verificações

---

## Os três comandos que você vai usar

**Conferir sem escrever nada** (sempre faça isso primeiro):

```sh
python3 scripts/tools/importar_animacao.py --ator luma --estado walk \
    --entrada ~/Downloads/pixellab_walk --dry-run
```

**Importar de verdade:**

```sh
python3 scripts/tools/importar_animacao.py --ator luma --estado walk \
    --entrada ~/Downloads/pixellab_walk
```

**Sobrescrever o que já existe** (só depois de aprovar o novo):

```sh
python3 scripts/tools/importar_animacao.py --ator luma --estado walk \
    --entrada ~/Downloads/pixellab_walk --forcar
```

---

## Se o PixelLab devolver 4 direções de uma vez

```sh
python3 scripts/tools/importar_animacao.py --ator luma --estado walk \
    --entrada ~/Downloads/pixellab_walk --direcoes 4
```

A ordem assumida é a que o PixelLab exporta: **sul, oeste, leste, norte**.

**Recomendação:** importe uma direção por vez. Aprove a Sul no F5 primeiro.
Se o estilo estiver errado, você corrigiu um quarto do trabalho em vez de tudo.

---

## Nomes de estado aceitos

`idle` · `walk` · `run` · `claw` · `bite` · `dodge` · `camouflage` · `swim` ·
`hurt` · `death` · `alert` · `attack`

Cada um recebe uma velocidade própria (definida em `montar_sprite_frames.py`).
`death`, `hurt`, `attack`, `claw`, `bite` e `dodge` **não** fecham em loop — os
outros sim.

---

## Canvas por ator

| Ator | Canvas | Fonte |
|---|---|---|
| Luma | 48x48 | TDE1, seção 3.2 |
| Sentinela | 32x32 | TDE1, seção 3.2 (múltiplo de 32) |
| Sucuri | 96x96 | minichefe |
| Cardume | 48x48 | perigo ambiental |
| Colosso | 160x128 | chefe |

---

## O que revisar na folha de contato

O arquivo `assets/sprites/luma/_contato_luma_walk_south.png` é a sua decisão.
Quatro perguntas, na ordem:

1. **É a mesma onça** em todos os frames? (o padrão de manchas tem de ser o mesmo)
2. **Os pés estão no mesmo nível?** (se um frame flutua, o alinhamento falhou)
3. **A cor está na paleta?** (nada de verde-acinzentado nem marrom-arroxeado)
4. **O ciclo respira?** (frame 3 tem de conectar com o frame 0 sem salto)

Se passar nas quatro, aprove. Se falhar na 1 ou na 4, o problema é do motor —
ajuste o prompt e gere de novo, não tente consertar à mão.

---

## Por que o script não sobrescreve sozinho

Se o PixelLab devolver 4 direções e só a Sul estiver boa, você importa Sul,
aprova no F5, e só então importa as outras três. Sem essa proteção, uma
geração ruim apagaria um clipe já aprovado.

---

## Os scripts, um por um

`scripts/tools/normalizar_frames.py` — etapas 4 e 5. Pode ser usado sozinho:

```sh
python3 scripts/tools/normalizar_frames.py --entrada bruto/ --saida assets/sprites/luma/ \
    --prefixo luma_walk_south --canvas 48x48 --folha revisar.png
```

`scripts/tools/montar_sprite_frames.py` — etapa 8. Descobre os PNGs e reescreve
o `.tres`:

```sh
python3 scripts/tools/montar_sprite_frames.py --pasta assets/sprites/luma \
    --saida assets/sprites/luma/sprite_frames.tres --ator luma
```

`scripts/tools/importar_animacao.py` — os quatro juntos, mais os testes.

---

## Verificação feita

- A normalização foi testada com um caso **ruim de propósito**: fundo branco
  opaco, 15 cores, contorno de 3 px e cada frame desenhado 2 px mais alto.
  Resultado: fundo removido, 2 cores (tan + contorno), pés alinhados.
- O `sprite_frames.tres` gerado por script foi colocado no lugar do original e
  a bateria completa rodou: **126 verificações, todas verdes**. Depois o
  original foi restaurado.
- Dois bugs foram corrigidos durante o teste: a linha dos pés vinha em
  coordenada absoluta do arquivo de origem (saía 50 num canvas de 48) e frames
  maiores que o canvas eram cortados em silêncio.

---

# PixelLab — conexão e o primeiro clipe

## Estado da conta (verificado em 02/12/2026)

```
crédito: US$ 0,00
plano:   trial (sem plano)
gerações: 40 de 40
```

**São 40 gerações para decidir.** Não são renováveis sem assinar. Trate como
orçamento de teste, não de produção.

## Conectar

A chave fica em `.secrets/pixellab.env` (na raiz do workspace, fora do git):

```
PIXELLAB_API_KEY=sua_chave
```

Conferir:

```sh
python3 scripts/tools/pixellab_client.py --saldo
```

## Custo do primeiro passo

Criar a Luma com 4 direções a 48x48: **1 geração**. A conta abre todas as
direções de uma vez, e a v3 usa a direção Sul como base para as outras três.

## O comando

```sh
python3 scripts/tools/pixellab_client.py --criar-personagem "..." --nome luma
```

Isso já envia:

- `target_palette` com as **12 cores do projeto** — o modelo gera dentro da
  paleta em vez de eu corrigir por aproximação depois
- `no_background: True`
- `outline: "single color black outline"` (o contorno da seção 3.3 do TDE1)
- `detail: "low detail"` — pixel art 48x48 não comporta detalhe médio

## Depois de criar

```sh
# animar idle (4 frames) na direção Sul
python3 scripts/tools/pixellab_client.py --animar <CHARACTER_ID> \
    --acao "idle breathing, alert posture" --direcao south --frames 4 \
    --saida tmp/pixellab_idle

# importar para o projeto (normaliza, nomeia, monta o .tres, roda os testes)
python3 scripts/tools/importar_animacao.py --ator luma --estado idle \
    --entrada tmp/pixellab_idle --direcao south --dry-run
```

O `--direcao south` vai sobrescrever o idle provisório da E01. **Faça o dry-run
primeiro e olhe a folha de contato** antes de importar de verdade.
