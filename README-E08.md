# Etapa E08 — Sucuri Territorial (minichefe)

Projeto Godot 4.7.2 · continua a partir da E07b

## O que esta etapa adiciona

O minichefe do bioma, descrito na **seção 5.2 do TDE1**. A luta é um ciclo de
quatro fases, e os tempos são os do documento — não foram ajustados "a olho".

| Fase | Duração | O que ela faz | O que o jogador faz |
|---|---|---|---|
| Observação | 2,0 s | Enrolada, guarda alta | Se aproxima ou foge |
| **Telegrafia** | **1,5 s** | Recolhe o tronco, tensiona; ondas de choque correm pelo chão | **Lê a direção e sai do caminho** |
| Bote | até 210 px | Dispara reto na direção travada | Esquiva lateral |
| **Recuperação** | **2,0 s** | Guarda baixa, dorso exposto | **Mordida carregada — dano dobrado** |

## A decisão que faz a luta funcionar

**A direção do bote trava no início da telegrafia, não no momento do bote.**

Se perseguisse o jogador até o fim do aviso, não haveria esquiva possível — só
corrida, e a esquiva de 0,34 s da E05 seria inútil. Travando a linha no começo
dos 1,5 s, o jogador tem tempo de ler para onde vai e sair por um flanco, que é
exatamente o "rolamento para o flanco lateral da criatura" descrito na 5.3.

## Por que o dano dobra na janela

A seção 5.2 diz que a mordida carregada na janela desfere "dano massivo".
Implementei como multiplicador ×2. Sem isso, a janela de 2 segundos seria só
uma pausa na luta em vez de ser o **prêmio por ter esquivado**.

E há a consequência inversa: **bater fora da janela devolve a Sucuri à
observação**, reiniciando o ciclo. Sem essa regra, o jogador poderia bater sem
parar e a luta viraria esponja de dano.

## Barra de vida do chefe

A seção 3.4 exige "uma barra horizontal larga no terço superior central com o
nome do oponente e seu indicador de vitalidade em Alerta Coral". Feito assim,
e com a fase escrita ao lado da barra (observando / ATACANDO / bote /
VULNERÁVEL) — a nota de acessibilidade da seção 3.4 proíbe que a cor seja o
único indicador de estado.

## Como testar no jogo

1. **F5** e ande para a direita até encontrar a Sucuri
2. Chegue perto — ela entra em **telegrafia**: as ondas de choque correm pelo
   chão e os olhos ficam coral
3. **Espere o bote e saia para o lado** com a esquiva
4. Quando ela parar, com a barra escrita **VULNERÁVEL**, segure a mordida
   carregada e solte — o dano é dobrado
5. Bata fora da janela e veja o ciclo reiniciar
6. Descarregue até zerar a barra do topo

## O que testar e me responder

- [ ] A telegrafia de 1,5 s dá tempo de reagir, ou é rápido demais?
- [ ] As ondas de choque no chão são visíveis o suficiente para avisar?
- [ ] Dá para perceber quando ela está **vulnerável**?
- [ ] A **direção travada** do bote fica clara — você sabe para onde ela vai?
- [ ] A luta é justa: dá para vencer sem tomar dano, ou é sorte?
- [ ] A barra do topo atrapalha a visão do campo?

## Bug encontrado pelo teste

**A Sucuri nunca encontrava o jogador.** Usei `get_tree().get_current_scene()`,
que devolve **nulo** quando a cena é instanciada por um script de teste (`-s`).
O ciclo inteiro ficava parado em observação e nenhuma fase começava.

É o **mesmo erro** que cometi no `RastroSensorial` na E04. Desta vez a correção
foi mais robusta: o chefe sobe pela árvore de nós procurando `Player` e, se não
achar, usa o grupo `"player"` — que o Luma agora registra em `_ready()`.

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
test_e07.gd      RESULTADO: 28 ok, 0 falhas
test_e08.gd      RESULTADO: 22 ok, 0 falhas

== TUDO VERDE ==  (178 verificações)
```

O `test_e08` mede os tempos de verdade, em frames:

```
telegrafia durou 1.52 s (91 frames)     <- documento pede 1,5
janela de punição durou 2.02 s (121)    <- documento pede 2,0
dano na janela: 2 (dobrado)
dano fora da janela: 1
bote acertou quem ficou no caminho (vida 3 -> 2)
```

Medir em tempo real, e não confiar na constante, foi o que pegou um erro na
primeira versão do teste: ele lia `_tempo` antes de a fase começar.

## Arquivos desta etapa

```
scripts/actors/sucuri.gd         (novo — o minichefe)
scenes/actors/sucuri.tscn        (novo)
scripts/ui/hud_desenho.gd        (barra de vida do chefe)
scripts/ui/hud.gd                (conexão com o chefe)
scripts/actors/luma.gd           (registra no grupo "player")
scenes/main.tscn                 (Sucuri instanciada)
tests/test_e08.gd                (novo)
```

## Próxima etapa

**E09 — Telas.** Abertura de 3 quadros, menu principal, painel de habilidades,
derrota e vitória, com a matriz de transições da seção 4.7 do documento. É a
etapa que transforma o projeto em entrega: hoje o F5 cai direto no jogo.
