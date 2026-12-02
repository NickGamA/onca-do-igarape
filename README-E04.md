# Etapa E04 — Rastro Sensorial

Projeto Godot 4.7.2 · continua a partir da E03

## O que esta etapa adiciona

A mecânica de assinatura do TDE1: **parar por 2 segundos revela pistas invisíveis**.

- `rastro.gd` — marca no chão (pegada, marca de garra, carcaça) que existe sempre,
  mas só fica visível quando Luma usa o sentido.
- `rastro_sensorial.gd` — o sentido em si. Conta o tempo parado, revela os rastros
  dentro de um raio e esconde quando Luma volta a andar.
- `sentinela.gd` — primeiro inimigo: patrulha entre dois pontos, tem cone de visão
  desenhado e persegue quando vê Luma.

## Por que esta mecânica importa

Ela obriga o jogador a **parar** num jogo de ação. O ritmo passa a alternar entre
paciência e explosão — exatamente o *core loop* da seção 5 do TDE1:

```
Observar Sinal → Escolher Abrigo → Aproximar Furtivamente → Atacar ou Evitar
```

Sem o Rastro, o jogo seria só esquiva e ataque. Com ele, existe um motivo para
não sair correndo.

## Como testar no jogo

1. Aperte **F5**
2. **Ande** — os rastros ficam invisíveis
3. **Pare** e fique parado 2 segundos — quatro marcas âmbar aparecem ao redor de Luma
4. **Ande de novo** — as marcas somem
5. Vá para a direita e observe a sentinela patrulhando com o cone de visão
6. Entre no cone — o contorno dela fica coral e ela persegue você

## O que testar e me responder

- [ ] Os rastros aparecem ao parar 2 segundos?
- [ ] Somem quando você anda?
- [ ] Os 2 segundos parecem longos demais, curtos demais, ou bons?
- [ ] Dá para ver a diferença entre pegada, marca de garra e carcaça?
- [ ] O cone de visão da sentinela está claro?
- [ ] Quando ela vê você, dá para perceber que foi detectada?

## Bug encontrado pelos testes

**A sentinela não andava.** Os testes mostraram 0,6 px de deslocamento em 40 frames.
A causa: ela nascia em `y=180`, que é **dentro da água** — e a água tem colisão desde
a E03. Ela estava presa, empurrando uma parede invisível. Movida para `y=250`, na
faixa de terra, e passou a patrulhar 22 px no mesmo intervalo.

Esse é o tipo de bug que só aparece ao rodar. Lendo o código, `position = Vector2(460, 180)`
parece perfeito.

## Decisões técnicas

**O rastro não é criado e destruído — ele é revelado.** A marca existe no mundo desde
o início; o que muda é a opacidade. Isso ensina ao jogador que o mundo tem informação
escondida, e não que o jogo "cria coisas" quando ele para. Também é mais barato.

**O sistema não sabe onde estão os rastros.** Ele pergunta ao grupo `"rastro"` e manda
revelar. Na E04 são 4; na E07 serão dezenas — e o código não muda.

**O cone de visão é desenhado, não é Area2D.** Para esta etapa, um `draw_colored_polygon`
é suficiente e mais barato. Na E06, com camuflagem, vale trocar por detecção real.

## Validação automatizada

```
tools/godot/run.sh --headless --path projects/onca-do-igarape -s tests/test_e04.gd
```

**17 verificações, 17 aprovadas.** Cobre: rastros no grupo, todos começando invisíveis,
não ativando em movimento, **não ativando antes de 2 s**, ativando depois, revelando
os próximos e escondendo os distantes, desativando ao andar, e a sentinela patrulhando
de verdade.

## Arquivos desta etapa

```
scripts/world/rastro.gd              (novo — a marca no chão)
scripts/actors/rastro_sensorial.gd   (novo — o sentido)
scripts/actors/sentinela.gd          (novo — inimigo patrulhador)
scenes/props/rastro.tscn             (novo)
scenes/actors/sentinela.tscn         (novo)
scenes/actors/luma.tscn              (RastroSensorial adicionado)
scenes/main.tscn                     (4 rastros + sentinela)
tests/test_e04.gd                    (novo)
```
