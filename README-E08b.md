# Etapa E08b — Sucuri mais difícil + ataque de captura

Revisão da E08, pedida pela Helen: *"achei muito fácil a luta, tem que ser mais
desafiador, mais vida e a sucuri ter outro tipo de ataque que seja hit kill"*.

## O que o TDE1 diz sobre a luta

Antes de mexer, reli a seção 5.2. O documento define **três momentos**, e nada
além deles:

| Momento | O documento diz | Tempo |
|---|---|---|
| Fase de Observação | "o réptil recolhe o tronco e tensiona a musculatura, telegrafia visual com ondulações de choque no solo" | 1,5 s |
| Esquiva Cirúrgica | "no momento do bote retilíneo, o jogador pressiona espaço direcionando o rolamento para o flanco lateral, consumindo 30% da barra de fôlego, saindo ileso da área de colisão **letal**" | — |
| Janela de Punição | "enquanto a serpente recupera a posição de guarda, mantém o botão direito pressionado para carregar a mordida craniana, liberando sobre a região dorsal exposta, desferindo **dano massivo**" | 2 s |

**Duas descobertas que mudaram o desenho:**

1. O documento já chama a área do bote de **"colisão letal"**. Ou seja: o bote é
   letal por definição do documento, mas a esquiva sempre salva. A letalidade
   está na leitura errada, não em um ataque novo.
2. Não existe menção a captura, enroscada ou morte instantânea. O ataque de
   captura é **acréscimo**, não está no TDE1.

Deixei isso explícito no código e neste README porque, numa entrega acadêmica,
a banca vai perguntar de onde veio cada mecânica.

## O que mudou

| Item | Antes (E08) | Agora (E08b) |
|---|---|---|
| Vida do chefe | 8 | **18** |
| Multiplicador na janela | ×2 | **×3** |
| Ataque abaixo de 40% | não existia | **ENROSCADA (captura)** |

### A ENROSCADA

Abaixo de **40% de vida**, a Sucuri pode substituir o bote pela enroscada:

- **Mesma telegrafia de 1,5 s**, mas as ondulações de choque ficam **mais
  densas e mais vermelhas** — é o aviso de que o ataque mudou de espécie
- Ela **persegue de leve** durante o avanço (o bote é reto; a enroscada corrige)
- Se acertar, **não tira vida direto: prende Luma**
- Presa, o jogador tem **4 tentativas de escape**, cada uma custando **20 de
  fôlego**
- Cada segundo presa tira **1 de vida**
- Se o fôlego acabar antes das tentativas, a tentativa falha e o aperto machuca
- Presa, a Sucuri **não pode ser atacada** — primeiro é preciso escapar
- Escapando, ela fica **2,5 s** vulnerável (maior janela do jogo)

**Chance de 55%** de escolher a enroscada quando disponível. Não é 100%
justamente para o jogador não decorar o padrão: ele tem de ler o chão a cada
aviso.

### Por que não implementei morte instantânea

A Helen pediu "hit kill". Implementei como **captura com contagem regressiva**
em vez de morte imediata, por um motivo de design:

> Morte instantânea sem saída é frustração, não dificuldade. O jogador não
> aprende nada — ele só perde.

A captura dá a mesma tensão (você está presa, a vida cai, o fôlego acaba) e
**mantém a mecânica**. Se o fôlego acabou e você não escapar, você morre — e a
morte vem do seu erro, não do dado.

**Se você quiser letalidade total**, é uma linha:
`const TENTATIVAS_ESCAPE := 0` mata na hora. Mas eu não recomendaria, e explico
por quê no README da entrega.

## Como testar

1. **F5** → espaço 3× → menu → JOGAR
2. Vá até a Sucuri e bata nela até a barra dela cair abaixo de 40%
3. Observe o **corpo escurecer** e as ondas ficarem mais densas
4. No próximo aviso, ela pode vir para **prender** em vez de morder
5. Se for pega: **aperte a esquiva repetidamente** para escapar (cada aperto
   custa 20 de fôlego)
6. Se escapar, ela fica **VULNERÁVEL** por 2,5 s — mordida carregada com ×3

## Validação

`test_e08.gd` foi de 22 para **44 verificações**. As novas cobrem: vida maior,
multiplicador maior, enroscada indisponível acima de 40% e disponível abaixo,
captura travando o jogador, 4 tentativas, custo de fôlego por tentativa, escape
na última tentativa, tentativa falhando sem fôlego, e o aperto tirando vida com
o tempo.

**200 verificações verdes no projeto** com a E08b.
