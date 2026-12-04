# Etapa E10 — Colosso do Remanso (chefe final)

O jacaré-açu anômalo da **seção 2 do TDE1**: escala colossal, focinho
exagerado, cristas pós-orbitais acentuadas, "coloração quase negra com faixas
amareladas nos flancos".

## As três fases

Cada fase muda o **repertório**, não só os números. É o que faz um chefe ser
três lutas em vez de uma luta longa.

| Fase | Vida | Ataques | O que ensina |
|---|---|---|---|
| **1** | 100–66% | Mordida, Investida | O básico: ler a telegrafia, esquivar, punir |
| **2** | 66–33% | + Varredura de cauda, Submersão | Que sair de lado já não basta |
| **3** | 33–0% | + Fúria | Que ele encadeia dois ataques e não há tempo de sobra |

### A varredura de cauda (fase 2)

Um arco de **180 graus** na frente dele. Esquivar para o lado **não resolve** —
tem de sair para trás. É a resposta direta a quem decorou a esquiva lateral
da fase 1.

### A submersão (fase 2)

Ele afunda por 0,7 s e **reaparece em outro ponto**, perto do jogador. Quem
ficar parado esperando leva o dano em área ao emergir. O corpo some do campo e
um anel de água denuncia onde ele está.

### A fúria (fase 3)

- Telegrafia de 1,3 s → **0,95 s**
- Recuperação de 2,2 s → **1,7 s**
- Ele **encadeia**: termina um ataque e emenda outro sem passar pela observação
- O corpo cresce 12% e ganha um pulso coral

## A regra de dano (herdada da E08c)

**Ele só é ferível na janela de punição.** Fora dela, escamas: o golpe é
bloqueado, com escudo visual. É o que transforma a luta em leitura de padrão
em vez de trocação.

Com 36 de vida e dano ×3 na janela, são **6 janelas aproveitadas** para vencer.

## Checkpoint

A seção 4.7 pede que a derrota devolva o jogador ao "último checkpoint". A
morte do Colosso leva à tela de **Vitória** automaticamente.

## Como testar

1. **F5** → Enter no menu → ande para a direita
2. O Colosso avança na sua direção (ele nunca fica parado)
3. **Fase 1**: espere a investida — o corredor coral no chão mostra por onde
   ele vai — e esquive para o lado
4. Nos 2,2 s seguintes a barra do HUD muda para **VULNERÁVEL**: mordida
   carregada, dano ×3
5. **Fase 2** aos 66%: cuidado com a **varredura** (arco de 180°) e com a
   **submersão**
6. **Fase 3** aos 33%: tudo mais rápido, e ele emenda ataques

## O que testar e me responder

- [ ] Ele dá medo? O tamanho e a animação convencem?
- [ ] As três fases são sentidas como lutas diferentes?
- [ ] A **varredura** pega quem tenta esquivar de lado (é o objetivo)?
- [ ] A **submersão** é justa — dá para prever onde ele reaparece?
- [ ] A fase 3 é difícil na medida ou injusta?
- [ ] A vitória depois da luta parece merecida?

## Validação

```
test_e01  20 · e02  27 · e03  17 · e04  17 · e05  21
test_e06  27 · e07  28 · e08  49 · e09  50 · e10  23
== TUDO VERDE ==  (272 verificações)
```

O `test_e10` cobre: vida e fase inicial, **golpe bloqueado fora da janela**,
dano ×3 na janela, transição para fase 2 e 3, tempos encurtados na fúria, ele
se movendo na observação, repertório correto por fase (fase 1 **não** tem
varredura), submersão deslocando 240 px, mordida acertando quem fica no
caminho, e **derrotá-lo levando à tela de vitória**.

## Dois bugs que o teste pegou

**1. O ataque não acertava nunca.** A `_direcao` era reescrita pelo estado de
observação no frame seguinte, então a mordida saía na direção errada. Corrigido
travando a direção no início da execução.

**2. O dano era anulado pelo i-frame da esquiva.** Usei `receber_dano()`, que
respeita a invencibilidade — então quem esquivava uma vez ficava imune ao
ataque seguinte. Agora é `forcar_dano()`, criado na E08c justamente para isso.

## Correção de compatibilidade (E10b)

O F5 fechava o debug com `Line 191: Expected indented block after "if" block`.
Duas construções frágeis de parser causavam isso, e o Godot 4.7.2 do meu
ambiente aceitava as duas — por isso não apareceu aqui:

1. `opcoes = ["mordida", "varredura"] if fase != Fase.UM else ["mordida"]`
   (linha 191/192): atribuir uma **lista** por ternário. Virou `if` explícito.
2. `_desenhar_botao("TENTAR NOVAMENTE" if i == 0 else "MENU", y,` — ternário
   com a expressão quebrada em duas linhas. Virou variável antes da chamada.

Também baixei o alvo do projeto de 4.7 para **4.3** (nada no código exige
4.7) e corrigi quatro rótulos que mandavam apertar **ESPAÇO** quando a
confirmação é **ENTER** desde a E08c — a interface estava mentindo.

## Nota sobre a arte

O Colosso é desenhado em `draw_*` com formas geométricas: focinho longo,
cristas dorsais, faixas amareladas nos flancos e cauda em dois segmentos.
Quando a arte final chegar, vira sprite; a lógica das fases não muda.
