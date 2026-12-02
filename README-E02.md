# Etapa E02 — Câmera e HUD

Projeto Godot 4.7.2 · continua a partir da E01

## O que esta etapa adiciona

- **Sala** (`scripts/world/sala.gd`): a câmera recebe limites a partir da área
  navegável, em vez de números fixos. Quando o cenário real chegar na E03,
  você ajusta dois vetores no inspetor e nada mais muda.
- **Vitals** (`scripts/actors/vitals.gd`): vida em 3 segmentos e barra de fôlego.
  Emite sinais; não desenha nada e não conhece o HUD.
- **HUD** em duas partes:
  - `hud.gd` (CanvasLayer) — só escuta os sinais e repassa;
  - `hud_desenho.gd` (Control) — só pinta.
- Vida em forma de **garra** (âmbar), barra de **fôlego** (verde-folha) e
  **seletor circular** de habilidade no canto inferior esquerdo.
- Área de teste ampliada para 960×540, com quatro árvores e limites nos quatro lados.

## Como testar no jogo

1. Importe e aperte **F5**
2. Ande até os quatro cantos da sala e observe a câmera **parar nas bordas**
3. Confira o HUD no canto superior esquerdo: 3 garras cheias e a barra de fôlego

Não há como perder vida pelo jogo ainda — o combate é a E05. Para ver o HUD
reagir, abra o Console Remoto do Godot e execute:

```gdscript
get_node("/root/Main/Player/Vitals").receber_dano(1)
get_node("/root/Main/Player/Vitals").gastar_folego(40)
```

A garra perde o preenchimento e a barra de fôlego desce. Depois de ~3 segundos
o fôlego começa a voltar sozinho.

## O que testar e me responder

- [ ] A câmera parou nas quatro bordas da sala?
- [ ] O HUD está legível sobre o cenário escuro?
- [ ] As garras parecem garras o suficiente, ou estão parecendo losangos?
- [ ] O seletor no canto inferior esquerdo atrapalha a visão do jogo?
- [ ] O tamanho do HUD está bom para 640×360?

## Decisões desta etapa (e por quê)

**CanvasLayer não desenha.** A primeira versão deste HUD tentava pintar dentro
do próprio CanvasLayer, e o Godot recusou na hora: `queue_redraw()` e `draw_rect()`
não existem fora de um `CanvasItem`. A separação em Control filho não é
preferência de estilo, é exigência do motor.

**O HUD é vetorial, não é textura.** Desenhar com `draw_*` significa que ele não
borra em nenhuma resolução e não depende de arte. Quando a prancha de HUD do
TDE1 (figura 8) estiver pronta, cada peça vira um `TextureRect` — a lógica dos
sinais não muda.

**A cor não é o único sinal.** Garra cheia é sólida, garra vazia é só contorno.
A barra de fôlego tem contorno sempre visível, e o contorno muda para coral
abaixo de 25%. Isso atende a nota de acessibilidade da seção 3.4 do TDE1, e
funciona mesmo imprimindo a tela em preto e branco.

**Vitals é separado do HUD.** O HUD descobre a vida por sinal, não lendo
variável. Na E05, quando o dano vier do inimigo, ninguém precisa saber que
o HUD existe.

## Validação automatizada

```
tools/godot/run.sh --headless --path projects/onca-do-igarape -s tests/test_e02.gd
```

**27 verificações, 27 aprovadas.** Cobre: limites da câmera casando com a área
da sala, suavização, vida começando em 3/3, fôlego cheio, HUD recebendo o
estado inicial, dano refletindo no HUD, gasto e recuperação de fôlego,
bloqueio de gasto acima do disponível, morte com sinal emitido, e
invulnerabilidade (base para a esquiva da E05).

## Arquivos desta etapa

```
scripts/world/sala.gd            (novo)
scripts/actors/vitals.gd         (novo)
scripts/ui/hud.gd                (novo — controlador)
scripts/ui/hud_desenho.gd        (novo — pintura)
scenes/ui/hud.tscn               (novo)
scenes/actors/luma.tscn          (Vitals adicionado)
scenes/main.tscn                 (Sala, HUD, área maior)
tests/test_e02.gd                (novo)
```
