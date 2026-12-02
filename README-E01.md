# Etapa E01 — Luma anda

Projeto Godot 4.7.2 · continua a partir da E00

## O que esta etapa adiciona

- Sprite de Luma em pixel art provisória, 48×48, olhando para as 4 direções
- Animação de repouso e de caminhada (2 quadros por direção)
- Movimento em 8 direções com WASD **e** setas
- Colisão de 24×18, menor que o sprite, como define o TDE1 (seção 3.3)
- Ordem de profundidade (y-sort): a onça passa na frente e atrás das árvores
- Câmera com amortecimento suave seguindo a Luma
- Cenário de teste com três árvores e limites do mapa

## Como testar

1. Importe o `project.godot` e aperte **F5**
2. Ande com **WASD** ou com as **setas**
3. Passe **por baixo** de uma árvore (a onça atrás do tronco) e **por cima** dela (a onça na frente)
4. Troque de direção na diagonal e observe a animação escolher o eixo dominante

## O que deve acontecer

- A onça anda nas 8 direções, sem andar mais rápido na diagonal
- A animação muda de direção conforme o movimento, sem piscar
- Ao parar, ela fica em repouso olhando para o último lado andado
- Ao passar diante de uma árvore, a onça aparece **na frente** do tronco
- Ao passar atrás, aparece **atrás**
- A câmera acompanha com suavização, sem tremer

## O que testar e me responder

- [ ] Andou nas 8 direções sem travar em nada?
- [ ] A animação está trocando corretamente (sem piscar na diagonal)?
- [ ] O y-sort funcionou? A onça passa na frente e atrás das árvores?
- [ ] A velocidade de 92 px/s parece boa, lenta ou rápida demais?
- [ ] O tamanho da onça na tela ficou legível?

## Parâmetros fáceis de ajustar

No nó `Player`, script `luma.gd`, exportados no inspetor:
- **velocidade** — padrão 92 px/s
- **aceleracao** — padrão 900 (sobe mais rápido)
- **desaceleracao** — padrão 1100 (para mais rápido)

## Decisões desta etapa (e por quê)

**O sprite fica 14 px acima da colisão.** A colisão de 24×18 fica no centro; o
sprite de 48×48 é desenhado para cima. Isso faz os **pés** pisarem no chão em vez
do meio da imagem, que é o que dá a sensação de profundidade em top-down.

**A câmera está no Player por enquanto.** Na E02 ela ganha limites por sala e o
amortecimento é refinado. Se o `Phantom Camera` for instalado, esta câmera é trocada.

**Arte provisória.** Estas formas existem para o código ser jogável e avaliável.
Quando a arte final chegar, basta substituir os PNGs em `assets/sprites/luma/`
mantendo os nomes — nenhuma linha de código muda.

**Sem combate, sem fôlego, sem camuflagem.** Deliberado. Cada uma chega na sua
etapa, e cada uma altera só o seu próprio bloco do script.

## Arquivos alterados nesta etapa

```
assets/sprites/luma/*.png          (12 quadros novos)
assets/sprites/luma/sprite_frames.tres
assets/tiles/arvore_teste.png
scenes/actors/luma.tscn
scenes/props/arvore.tscn
scripts/actors/luma.gd
scenes/main.tscn
scripts/debug/fundo_teste.gd
```

---

## Validação automatizada (rodada por mim, não por você)

Esta etapa inclui `tests/test_e01.gd`. Rodei no Godot 4.7.2 dentro do meu ambiente:

```
tools/godot/run.sh --headless --path projects/onca-do-igarape -s tests/test_e01.gd
```

Resultado: **21 verificações, 21 aprovadas.**

O teste cobre: cena carrega, Player é CharacterBody2D, colisão 24×18,
as 8 animações existem, walk tem 2 quadros, y-sort ligado no Player e nas árvores,
câmera com suavização, a Luma **anda de verdade** (41,7 px em 30 frames com input simulado),
a animação vira `walk_east` durante o movimento, para ao soltar a tecla,
as 11 ações do InputMap existem, viewport 640×360, filtro Nearest, stretch viewport.

### Dois bugs que o teste encontrou e eu corrigi

1. **Colisão estava 20×20**, não 24×18 — o `size` do `RectangleShape2D` não tinha
   sido escrito no `.tscn` e o Godot usou o padrão. Isso mudava a área de
   colisão da onça e ia causar encaixe errado nas paredes depois.
2. **Teste de animação olhava depois de parar** — falha do próprio teste, não do jogo.
   Corrigido para verificar durante o movimento.

Os dois só apareceram porque o projeto rodou. Inspeção de arquivo não pegaria o primeiro.
