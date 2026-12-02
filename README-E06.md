# Etapa E06 — Camuflagem

Projeto Godot 4.7.2 · continua a partir da E05

## O que esta etapa adiciona

A habilidade que fecha o ciclo furtivo do TDE1: **Luma desaparece da vista da
sentinela enquanto o fôlego aguenta.**

| Parâmetro | Valor | Por quê |
|---|---|---|
| Drenagem | 17/s | ~5,9 s de camuflagem com fôlego cheio |
| Fôlego mínimo para entrar | 14 | Evita entrar com o tanque vazio e cair no mesmo frame |
| Opacidade | 0,16 | Quase invisível para o inimigo, ainda visível para quem joga |
| Transição | 0,22 s | Dissolve, não pisca |

## As duas regras que impedem a camuflagem de quebrar o jogo

Sem estas duas, a camuflagem substituiria o combate inteiro.

**1. Ela custa fôlego continuamente.** O tempo escondida é tempo que você não
tem para esquivar. Não é um botão de invencibilidade — é uma decisão sobre onde
gastar o mesmo recurso. E, enquanto camuflada, a recuperação natural fica
bloqueada: sem isso, drenagem e recuperação competiriam e o fôlego ficaria
parado num valor médio, com a camuflagem nunca terminando.

**2. Atacar ou esquivar revela na hora.** Se você pudesse bater de dentro do
esconderijo, nunca mais sairia dele. O combate chama `revelar()` **antes** de
gastar o fôlego da ação — então tentar atacar camuflada revela e cobra o custo,
que é a consequência certa.

## Como testar no jogo

1. **F5**
2. Aperte o botão de **camuflagem** (`toggle_camouflage`)
3. Luma fica translúcida, com uma ondulação verde ao redor
4. A barra de fôlego começa a cair sozinha
5. **Entre no cone da sentinela** — ela não reage
6. **Ataque** enquanto camuflada — Luma aparece e o golpe sai
7. Deixe o fôlego acabar — a camuflagem cai sozinha
8. Tente camuflar com o fôlego quase zerado — não entra

## O que testar e me responder

- [ ] Luma camuflada está no ponto certo — dá para se localizar sem entregar a posição?
- [ ] A ondulação verde ao redor é legível ou polui?
- [ ] A drenagem parece justa, ou a camuflagem acaba rápido demais?
- [ ] A sentinela deixar de ver é convincente, ou parece que ela "esqueceu"?
- [ ] Atacar revelando na hora faz sentido, ou é frustrante?

## Mudança de plano — e por que mudei

No README da E05 eu escrevi que na E06 trocaria o cone desenhado por
**detecção real com Area2D**. Não fiz isso, e devo a explicação.

Ao implementar, ficou claro que a Area2D não resolveria o problema que eu
imaginei. O que a camuflagem precisa é **interromper a detecção na origem** —
uma checagem antes do teste de ângulo. Uma Area2D só diria "há um corpo nesta
região", e eu ainda teria que perguntar "esse corpo está camuflado?". Seria uma
consulta física a mais por frame para chegar à mesma resposta.

A Area2D passa a valer quando houver **vários inimigos e obstáculos** — na E07,
com água e linha de visão bloqueada por tronco, aí a checagem de região vira
necessária de verdade. Adiar foi a decisão certa; fazer agora seria complexidade
sem retorno.

## Validação automatizada

```
cd projects/onca-do-igarape && ./tests/rodar_todos.sh
```

```
test_e01.gd      RESULTADO: 19 ok, 0 falhas
test_e02.gd      RESULTADO: 27 ok, 0 falhas
test_e03.gd      RESULTADO: 15 ok, 0 falhas
test_e04.gd      RESULTADO: 17 ok, 0 falhas
test_e05.gd      RESULTADO: 21 ok, 0 falhas
test_e06.gd      RESULTADO: 17 ok, 0 falhas

== TUDO VERDE ==
```

**116 verificações, todas aprovadas.** A E06 cobre: ativar drena fôlego,
transição de opacidade, drenagem contínua, sentinela não vendo mesmo de frente,
ataque revelando, esquiva revelando, desativação automática por falta de fôlego,
sinal de interrupção e bloqueio com fôlego abaixo do mínimo.

Nenhum bug nesta etapa — a primeira vez que isso acontece no projeto. A razão
provável: as duas etapas anteriores forçaram as correções de camada de física e
de dono do movimento, então a base estava sólida quando a camuflagem chegou.

## Arquivos desta etapa

```
scripts/actors/camuflagem.gd     (novo — a habilidade)
scenes/actors/luma.tscn          (nó Camuflagem)
scripts/actors/combate.gd        (revela ao atacar e ao esquivar)
scripts/actors/sentinela.gd      (não vê quem está camuflada; persegue o último ponto)
scripts/actors/vitals.gd         (bloquear_recuperacao)
tests/test_e06.gd                (novo)
```

## Próxima etapa

**E07 — Água e natação.** É a maior das etapas "opcionais" que você decidiu
manter. Traz: entrada e saída da água, fôlego consumido ao mergulhar (o mesmo
recurso, mais uma pressão sobre ele), velocidade reduzida na água, e a linha de
visão da sentinela bloqueada por troncos e raízes — o momento em que a Area2D
que adiei na E06 passa a ser necessária.

---

# Adendo E06b — Camuflagem só em vegetação alta (02/12, pedido da Helen)

## O que mudou

A camuflagem deixou de funcionar em qualquer lugar. Agora exige **vegetação alta**:
Luma precisa estar dentro de uma das zonas de mato para se esconder. Fora delas,
apertar o botão não faz nada — e um X coral aparece sobre ela por meio segundo
para deixar claro que foi uma regra, não um bug.

## Por que isso melhora o jogo

Sem a restrição, camuflagem era um botão que sempre funciona: o jogador nunca
precisa ler o cenário, só apertar. Com ela, **a vegetação vira terreno tático** —
entrar e sair do mato passa a ser decisão de rota, e o jogador aprende onde os
inimigos não chegam.

Também resolve coerência: uma onça que desaparece no meio da água ou da terra
batida não faz sentido.

## Como foi feito

`vegetacao_alta.gd` — `Area2D` que se registra no grupo `"vegetacao_alta"` e
responde `contem(corpo)`. A `Camuflagem` pergunta a cada frame se o Player está
dentro de alguma zona.

**Decisão técnica:** `contem()` é um teste **geométrico** — converte a posição
global do corpo para o espaço local da zona e compara com metade do
`RectangleShape2D`. Não usei `overlaps_body()`, porque a `Area2D` só atualiza a
lista de sobreposições **depois** do passo da física: um corpo teleportado fica
"fora" por um ou dois frames, e como a camuflagem lê isso a cada frame, isso
produziria um solavanco ao entrar no mato. O teste geométrico é imediato e
independente do framerate.

Sair da vegetação **desativa a camuflagem na hora**. Não é punição: ela não tem
onde se esconder no descampado.

## Arte nova

O jogo não tinha arte de mato alto — as zonas apareciam como retângulos
tracejados vazios. Gerei 4 variações de 32x32 (`scripts/gen_mato_alto.py`) e
desenhei um campo de teste para confirmar que os tiles casam entre si. Só então
plantei nas zonas.

Por que gerar por código e não por IA de imagem: mato alto é um **padrão que se
repete em grade de 32x32**. Uma IA desenha bonito e não desenha repetível — a
borda de um tile não casa com a do vizinho, e o campo vira mosaico de manchas.

## Validação

`test_e06.gd` foi de 17 para **27 verificações**. As novas cobrem: 3 zonas no
nível, não camuflar fora, sinal `camuflagem_negada`, retorno visual, camuflar
dentro, e sair da vegetação desativar sozinho.

```
test_e01.gd      RESULTADO: 19 ok, 0 falhas
test_e02.gd      RESULTADO: 27 ok, 0 falhas
test_e03.gd      RESULTADO: 15 ok, 0 falhas
test_e04.gd      RESULTADO: 17 ok, 0 falhas
test_e05.gd      RESULTADO: 21 ok, 0 falhas
test_e06.gd      RESULTADO: 27 ok, 0 falhas

== TUDO VERDE ==  (126 verificações)
```

## Bug encontrado (o terceiro de camada de física neste projeto)

O `Player` nunca tinha sido colocado na camada 3 (`player`) — só a **máscara**
foi ajustada na E05. Ele continuava na camada 1. Isso passou despercebido porque
nada consultava a camada do Player... até a vegetação precisar fazer exatamente
isso: nenhuma zona o reconhecia como corpo sobreposto.

Corrigido: `collision_layer = 4` (camada 3 na numeração de bits do Godot).

Vale registrar o padrão: **três bugs de camada de física em três etapas
seguidas**. É o tipo de erro que o `.tscn` esconde porque o número não aparece
como código.
