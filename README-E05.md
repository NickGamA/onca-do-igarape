# Etapa E05 — Combate

Projeto Godot 4.7.2 · continua a partir da E04

## O que esta etapa adiciona

Três ações com custos e propósitos diferentes. A regra que organiza tudo:
**o fôlego é o recurso que decide, não a vida.**

| Ação | Custo | Dano | Tempo | Para que serve |
|---|---|---|---|---|
| Ataque rápido | 8 | 1 | 0,35 s | Bater e sair |
| Ataque carregado | 12–22 | 2–4 | 0,7–1,2 s | O compromisso |
| Esquiva | 18 | — | 0,34 s | A resposta |

O ataque carregado gasta entre 55% e 100% do custo conforme a carga, então
segurar no meio é uma escolha legítima, não um botão desperdiçado.

## Por que isso não é só "três botões"

Se toda ação custasse o mesmo, não haveria escolha — haveria spam. O que faz a
seção 5 do TDE1 funcionar é que **cada ação tem uma consequência diferente**:

- O **rápido** você pode errar. Custa pouco, recupera rápido.
- O **carregado** você não pode errar. Custa 22 de 100 de fôlego, e sem fôlego
  você não esquiva. Errar o carregado é ficar exposto por ~1 segundo.
- A **esquiva** não faz dano. É 18 de fôlego que você gastou sem avançar.

E há o detalhe que amarra tudo: **a esquiva não recupera fôlego enquanto está
acontecendo**. Você paga para ficar vivo e depois reconstrói.

## Como testar no jogo

1. **F5**
2. **Clique esquerdo / ataque rápido** — meia-lua branca curta
3. **Segure o botão do ataque carregado** — um anel âmbar enche ao redor de Luma
4. **Solte antes de encher** — dano 2, meia-lua menor
5. **Solte com o anel cheio** — dano 4, meia-lua dourada maior
6. **Esquiva** — Luma rola e fica invulnerável 0,24 s (teste levar dano durante)
7. Vá até a sentinela e **bata nela** — ela pisca, é empurrada e fica atordoada
   0,45 s. Esse é o seu contra-ataque.
8. **Descarregue o fôlego** batendo sem parar — quando zerar, nada funciona.
   Essa é a lição da etapa.

## O que testar e me responder

- [ ] O anel de carga enche de forma legível?
- [ ] Dá para sentir a diferença de peso entre os dois ataques?
- [ ] O fôlego acaba rápido demais, devagar demais, ou na medida?
- [ ] A esquiva parece um rolamento ou um teleporte?
- [ ] Quando a sentinela leva dano, fica claro que ela foi atingida?
- [ ] **O cone da sentinela agora está discreto como você pediu?**

## Quatro bugs que só apareceram ao rodar

**1. A sentinela estava na camada de física errada.** Ela usava a camada 1
(terreno), não a 4 (inimigo). A consulta do golpe procurava na camada 4 — e
nunca achava nada. O jogador batia no vazio e nada acontecia. Nenhuma linha de
código parecia errada; o erro estava no `.tscn`.

**2. Luma também estava na camada errada**, e por isso atravessava a sentinela
e podia andar sobre a água. Corrigido: máscara 3 (terreno + água).

**3. Cada ação rodava em dobro.** O `Combate` chamava `avancar_tempo()` e o
`Luma` chamava de novo no mesmo frame. Resultado: a esquiva andava 44 px em vez
de 92. A correção foi dar **um único dono** ao movimento — o Combate, com
`process_physics_priority = -10` para rodar antes do Player.

**4. Meu próprio teste estava errado** com a carga: eu apertava e soltava no
mesmo frame, então a carga nunca subia. E a sentinela patrulhava durante os
80 frames de carga, saindo de perto antes do golpe sair. Os dois eram erros
do teste, não do jogo — mas só apareceram porque eu fui atrás de cada falha.

## Decisão técnica: consulta direta em vez de Area2D

O golpe usa `intersect_shape` no espaço físico, não uma `Area2D`. Motivo: uma
Area2D só reporta o que está dentro dela **no frame seguinte**, e a janela de
dano do ataque rápido é de 0,10 s. Chegar um frame atrasado já é perder o golpe.
A consulta direta é síncrona, determinística e testável.

## Validação automatizada

```
cd projects/onca-do-igarape && ./tests/rodar_todos.sh
```

Novo runner que roda a bateria inteira de uma vez:

```
test_e01.gd      RESULTADO: 19 ok, 0 falhas
test_e02.gd      RESULTADO: 27 ok, 0 falhas
test_e03.gd      RESULTADO: 15 ok, 0 falhas
test_e04.gd      RESULTADO: 17 ok, 0 falhas
test_e05.gd      RESULTADO: 21 ok, 0 falhas

== TUDO VERDE ==
```

**99 verificações, todas aprovadas.** A E05 cobre sozinha: custo de fôlego por
ataque, dano rápido = 1, dano carregado = 4 no máximo, bloqueio sem fôlego,
fôlego nunca negativo, invencibilidade da esquiva, dano ignorado durante ela,
distância da esquiva (88,6 px de 92), morte da sentinela e remoção da cena.

## Correções de etapas anteriores nesta rodada

- **Cone da sentinela** (seu pedido): era um polígono chapado de opacidade
  única — um holofote. Agora é um **gradiente em 5 fatias** que dissolve até
  quase nada na ponta, com duas linhas-guia fracas nas bordas. O aviso de
  alerta passou a ser **intensidade**, não cor berrante.
- **Teste da E01** estava obsoleto: checava `Arvore1`, que saiu na E03.

## Arquivos desta etapa

```
scripts/actors/combate.gd          (novo — as três ações)
scenes/actors/luma.tscn            (nó Combate; camada de física)
scenes/actors/sentinela.tscn       (camada 4; colisor)
scripts/actors/sentinela.gd        (vida, dano, atordoamento, morte)
scripts/actors/luma.gd             (cede o movimento ao Combate)
scripts/actors/vitals.gd           (invencibilidade temporária)
tests/test_e05.gd                  (novo)
tests/rodar_todos.sh               (novo — bateria completa)
```

## Próxima etapa

**E06 — Camuflagem.** A habilidade que fecha o ciclo furtivo: Luma fica
invisível, mas o fôlego cai enquanto está camuflada. É a etapa em que o cone
da sentinela passa a ser detectado de verdade (Area2D), porque agora existe um
estado que precisa interromper a detecção.
