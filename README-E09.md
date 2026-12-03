# Etapa E09 — Telas e transições

Implementa a **seção 4 do TDE1** (as seis telas) e a **seção 4.7** (a matriz de
transições), ponto por ponto.

## As seis telas

| Tela | Seção | O que tem |
|---|---|---|
| Abertura cinemática | 4.1 | 3 quadros: Aconchego, O Ataque, Luma Desperta. Espaço avança, Esc pula |
| Menu principal | 4.2 | Título, JOGAR, HABILIDADES, água ondulando no rodapé |
| Gameplay | 4.3 | O jogo em si, com o HUD da E02 |
| Painel de habilidades | 4.4 | Fundo a 86% de opacidade, 4 habilidades com caixa de desbloqueio |
| Derrota | 4.5 | Garra riscada, TENTAR NOVAMENTE e MENU |
| Vitória | 4.6 | Alvorecer em degradê, a onça contra o sol, MENU |

## A matriz de transições (4.7), implementada inteira

```
Abertura   --espaço 3x / Esc-->  Menu
Menu       --Jogar-->           Gameplay
Menu       --Habilidades-->     Painel
Gameplay   --Tab-->             Painel      (congela o jogo)
Painel     --Tab / Esc-->       Gameplay    (descongela)
Gameplay   --vida zero-->       Derrota
Derrota    --Tentar Novamente-> Gameplay    (volta ao checkpoint)
Gameplay   --Colosso cai-->     Vitória
Vitória    --Menu-->            Menu
```

## Três decisões técnicas

**1. Um gerenciador, não troca de cena.** A matriz tem transições que voltam ao
MESMO estado — "tentar novamente" e a pausa do painel. Trocar de cena recriaria
o nível inteiro e perderia o estado, que é exatamente o que "restaura a partir
do último checkpoint" quer evitar. O jogo vive sob um contêiner `Jogo` que é
congelado, escondido ou mostrado.

**2. Congelar o contêiner, não a árvore.** A primeira versão usava
`get_tree().paused = true`. Isso parava **também o gerenciador e a UI**, e o
jogador ficava preso na tela sem conseguir sair — o teste pegou na hora.
Agora é `_jogo.process_mode = DISABLED`, e a UI/gerenciador rodam em
`PROCESS_MODE_ALWAYS`.

**3. Telas em código, não seis `.tscn`.** São seis telas simples: texto
centralizado, três botões, uma lista. Seis cenas com `Control` e `Label` dariam
mais arquivos do que conteúdo, e nenhuma tem comportamento próprio. Cada bloco
vira textura quando a arte chegar, e a lógica não muda.

## Como testar

1. **F5** — abre na abertura
2. **Espaço 3×** para passar os quadros, ou **Esc** para pular
3. No menu: **Espaço** joga, **Tab** abre habilidades
4. No jogo: **Tab** abre o painel (o jogo congela atrás)
5. **Tab** ou **Esc** fecha e descongela
6. Deixe a Sucuri matar você — vai para a derrota
7. **Espaço** tenta de novo: Luma volta ao checkpoint com vida cheia

## O que testar e me responder

- [ ] Os 3 quadros da abertura contam a história ou ficam confusos?
- [ ] O menu dá vontade de apertar JOGAR?
- [ ] O painel de habilidades é legível?
- [ ] A tela de derrota dá raiva no bom sentido, ou no ruim?
- [ ] O jogo congelar no painel é perceptível?
- [ ] Voltar do "tentar novamente" é rápido o suficiente?

## Validação

`test_e09.gd` — 34 verificações, cobrindo **a matriz inteira**: cada uma das
9 transições, o congelamento e descongelamento do jogo, restauração do
checkpoint com vida cheia, e as 4 habilidades com 1 bloqueada.

```
test_e01.gd  19 · test_e02  27 · test_e03  17 · test_e04  17
test_e05.gd  21 · test_e06  27 · test_e07  28 · test_e08  44
test_e09.gd  34
== TUDO VERDE ==  (234 verificações)
```

## Dois bugs que o teste pegou

**1. O gerenciador se congelava junto.** `get_tree().paused = true` parava o
próprio nó que lê o input. Corrigido para congelar só o contêiner do jogo.

**2. `root` é reservado.** Em `SceneTree`, `root` é a janela raiz do motor.
Declarar `var root` na função de teste e atribuir a cena instanciada fazia o
gerenciador herdar um pai nulo — três `SCRIPT ERROR` silenciosos e metade dos
testes falhando por um motivo que não tinha nada a ver com as telas.

## Nota sobre o render

As imagens das telas foram reconstruídas com Pillow a partir das mesmas
fórmulas do `telas_desenho.gd`, porque o pod roda Godot **headless** e
`get_texture().get_image()` devolve nulo sem servidor gráfico. O F5 na sua
máquina é que mostra o real.

## Próxima etapa

**E10 — Colosso do Remanso** (opcional no plano, você optou por fazer): chefe
final em 3 fases. Depois, **E11 — Entrega** (export PC e build final).
