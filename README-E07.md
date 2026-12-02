# Etapa E07 — Água e Natação

Projeto Godot 4.7.2 · continua a partir da E06b

## O que esta etapa adiciona

A água deixou de ser parede e passou a ser passagem. Luma nada — mas nadar custa.

| Parâmetro | Terra | Água rasa | Água profunda |
|---|---|---|---|
| Velocidade | 100% | 78% | 55% |
| Fôlego | não drena | 4,5/s | 11,0/s |
| Tempo até zerar | — | ~22 s | ~9 s |

## Por que isso muda o jogo

A E06 ensinou que **esconder-se** custa fôlego. A E07 ensina que **atravessar o
cenário** custa o mesmo recurso. O fôlego vira o eixo: a barra verde-folha do
HUD, que na E02 era só um medidor, agora é o que decide a rota.

E tem uma consequência de mapa: antes, a água dividia o mundo em ilhas e o
jogador só andava pelas faixas de terra. Agora existe atalho pela água —
mais rápido no trajeto, mais caro no recurso. É a primeira decisão de rota de
verdade do projeto.

## Regra que evitei de propósito

**Fôlego zerado na água não mata.** Luma é uma onça; nadar é instinto, não
habilidade que se perde. O que acontece é que sem fôlego a esquiva e a
camuflagem ficam impraticáveis até a barra voltar. Punir com morte seria
transformar exploração em armadilha.

## Como foi feito

**A água não virou `Area2D`.** O nível já sabe onde está a água — é o mapa de
texto. `nivel.gd` ganhou `meio_em(posicao)`: converte a posição global em
coordenada de tile e devolve 0 (terra), 1 (rasa) ou 2 (profunda). Uma `Area2D`
por tile de água seriam centenas de nós para responder o que um `match` em uma
string responde. A `Area2D` volta a valer quando a forma da água deixar de ser
regular.

**A colisão da água foi removida do TileSet.** Desde a E03, os tiles 2 e 3
tinham polígono de física. Na E07 eles perdem a colisão: o corpo de Luma agora
entra neles. Quem decide se ela anda ou nada é o nó `Natacao`, não o tile.

## Mapa das direções do PixelLab

Este é o aprendizado que a E07 carrega junto. O PixelLab entrega as 8 direções
numa ordem que **não** é a documentada, e por índice eu teria instalado a onça
virada para o lado errado. Conferi uma a uma:

| Arquivo | Direção real |
|---|---|
| img 0 | Leste (perfil, focinho à direita) |
| img 1 | Oeste (perfil, focinho à esquerda) |
| img 2 | Norte (de costas) |
| img 3 | Sul (de frente) |
| img 4–7 | Diagonais (não usadas — o TDE1 pede 4 direções) |

**Regra prática:** nunca instalar direção por índice. Abrir a prancha e olhar.

## Luma nova instalada

As 4 direções do PixelLab substituíram os sprites provisórios da E01. O
`idle` agora tem a onça real: quadrupede, rosetas com ponto interno, pelagem
âmbar, contorno de 1 px.

O que ainda é provisório: `walk` (2 quadros desenhados por código). A nova
`idle` não tem ciclo de caminhada correspondente — animar o `walk` é o próximo
trabalho do pipeline, e agora existe uma referência de estilo aprovada para
o PixelLab usar.

## Validação automatizada

```
cd projects/onca-do-igarape && ./tests/rodar_todos.sh
```

```
test_e01.gd      RESULTADO: 19 ok, 0 falhas
test_e02.gd      RESULTADO: 27 ok, 0 falhas
test_e03.gd      RESULTADO: 17 ok, 0 falhas
test_e04.gd      RESULTADO: 17 ok, 0 falhas
test_e05.gd      RESULTADO: 21 ok, 0 falhas
test_e06.gd      RESULTADO: 27 ok, 0 falhas
test_e07.gd      RESULTADO: 21 ok, 0 falhas

== TUDO VERDE ==  (149 verificações)
```

A E07 cobre sozinha: reconhecimento dos três meios pelo mapa, ausência de
drenagem em terra, drenagem maior na água profunda que na rasa, fatores de
velocidade, sinais de entrada e saída, **Luma atravessando a água andando**
(151 px) e **fôlego zerado não tirando vida**.

## Teste da E03 atualizado, não removido

O `test_e03` verificava que a água **tinha** colisão. Essa era a regra certa na
E03 e é a regra errada na E07. Atualizei a verificação para o inverso — e ela
continua valendo: garante que nenhum tile de água voltou a ganhar colisão por
acidente, o que travaria a natação.

## Arquivos desta etapa

```
scripts/actors/natacao.gd        (novo — meio, drenagem, velocidade)
scripts/world/nivel.gd           (meio_em, caractere_em; BLOQUEIA vazio)
assets/tiles/terreno.tres        (água sem colisão)
scripts/actors/luma.gd           (velocidade vem do meio)
scenes/actors/luma.tscn          (nó Natacao)
assets/sprites/luma/*.png        (4 direções novas do PixelLab)
tests/test_e07.gd                (novo)
tests/test_e03.gd                (regra da água atualizada)
```

## Próxima etapa

**E08 — Escalada de raiz.** Ponto de deslocamento vertical: Luma sobe por
troncos e raízes para alcançar terreno alto e escapar de água profunda. É a
última mecânica de movimentação do documento. Depois dela, só falta o Colosso
(E09/E10) e as telas (E11).

---

# Correção pós-revisão (02/12, 17:54)

## Bug: o fôlego não regenerava ao sair da água

Relatado pela Helen. Real, e o pior tipo: os testes da E07 passavam porque
nenhum deles **saía** da água e verificava a barra depois.

### Causa

`vitals.gd` controlava a recuperação com um booleano:

```gdscript
func gastar_folego(quantidade):
    ...
    _recuperando = false   # ← desligava para sempre
```

Isso funcionava quando o gasto era pontual (atacar, esquivar, uma vez por
ação). A natação passou a gastar **a cada frame**, então o último gasto
desligava a recuperação — e nada voltava a ligá-la. Ao sair da água, a barra
ficava parada no valor em que estava.

A camuflagem tinha o mesmo problema, mas o `desativar()` chamava
`liberar_recuperacao()` e escondia o defeito. Nadar não tinha esse passo.

### Correção

O booleano virou uma **janela de pausa** de 0,35 s. Gastar abre a janela;
quando ela fecha, a recuperação volta sozinha. Não existe mais estado
"travado" — se algo parar de gastar, a barra volta no frame seguinte.

Motivo de manter a pausa em vez de recuperar sempre: sem ela, a drenagem da
camuflagem competiria com a recuperação e a habilidade nunca acabaria. Era
esse o motivo original do booleano; a pausa preserva o motivo sem o defeito.

Foi adicionado `drenar_folego(por_segundo, delta)` para drenagem contínua, e
natação e camuflagem passaram a usá-lo em vez de `gastar_folego()`.

### Prova

O `test_e07` ganhou 7 verificações novas, e a primeira delas falharia no
código antigo:

```
fôlego depois de 2 s nadando: 77.8
fôlego em terra: 77.8 -> 100.0
OK    fôlego REGENERA em terra depois de nadar (77.8 -> 100.0)
OK    fôlego chega perto do máximo (100.0)
OK    fôlego REGENERA ao sair da camuflagem (82.7 -> 100.0)
```

## Ajuste: velocidade na água

A Helen avaliou como "quase igual à terra". Reduzido:

| Meio | Antes | Agora |
|---|---|---|
| Água rasa | 78% | **62%** |
| Água profunda | 55% | **40%** |

## Estado

```
test_e01.gd      RESULTADO: 19 ok, 0 falhas
test_e02.gd      RESULTADO: 27 ok, 0 falhas
test_e03.gd      RESULTADO: 17 ok, 0 falhas
test_e04.gd      RESULTADO: 17 ok, 0 falhas
test_e05.gd      RESULTADO: 21 ok, 0 falhas
test_e06.gd      RESULTADO: 27 ok, 0 falhas
test_e07.gd      RESULTADO: 28 ok, 0 falhas

== TUDO VERDE ==  (156 verificações)
```
