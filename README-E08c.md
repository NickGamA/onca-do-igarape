# Etapa E08c — Correções de input e da luta com a Sucuri

Revisão pedida pela Helen em 03/12. Três problemas, todos corrigidos e
cobertos por teste.

## 1. O mesmo toque iniciava o jogo e disparava a esquiva

**Causa:** `dodge_roll` usa **Espaço** (TDE1, seção 5.2) e a ação `ui_accept`
do Godot também usa **Espaço**. Ao confirmar o menu, o mesmo toque chegava ao
Player no primeiro frame.

**Correção, em duas camadas:**

- **Confirmação da tela** passou a ser **Enter, E ou clique** — nunca Espaço.
  Espaço continua sendo só esquiva.
- **Trava de input de 0,30 s** ao entrar no jogo (`trava_input` no Player e
  no Combate). É a rede de segurança: qualquer toque que venha da transição
  é engolido, independente de qual tecla foi.

## 2. A Sucuri estava lenta e virou saco de pancada

**Causa:** velocidade de observação era 26 px/s — ela mal se mexia, e o
jogador tinha tempo infinito para bater.

**Correção:** 95 px/s na observação, 420 no bote (era 340) e 470 na
enroscada (era 400).

## 3. Ataque rápido quando você encosta nela

**Novo:** dentro de **52 px**, ela dispara uma cabeçada imediata.

| Parâmetro | Valor |
|---|---|
| Alcance que dispara | 52 px |
| Telegrafia | **0,35 s** (contra 1,5 s do bote) |
| Alcance do avanço | 70 px |
| Velocidade | 260 px/s |

Não é um bote: é curto e rápido. Serve para punir quem fica colado batendo.
Ela não fica mais parada esperando ser golpeada.

## 4. Única janela de dano: depois do bote

**Mudança de regra.** Antes, qualquer golpe tirava vida — e fora da janela a
Sucuri ainda voltava à observação, então dava para vencê-la no soco sem
esperar o ciclo.

**Agora:** fora da janela de punição, o golpe é **bloqueado** (com aviso visual
de escudo e um anel âmbar no HUD escrito **BLINDADA**). A vida dela só cai nos
**2 segundos** seguintes a um bote que erra ou a uma enroscada que erra — e
nesses 2 s o dano é **×3**.

Fluxo resultante:

```
   longe  →  telegrafia 1,5s  →  bote  →  errou  →  2s VULNERÁVEL (dano ×3)
   perto  →  cabeçada 0,35s   →  avança →  errou  →  2s VULNERÁVEL (dano ×3)
   <40%   →  enroscada        →  prende →  escapar → 2,5s VULNERÁVEL (dano ×3)
```

**É isso que torna a luta uma luta:** você não pode bater quando quiser, só
quando ela erra. E ela nunca fica inerte.

## Como testar

1. **F5** — Espaço 3× na abertura, **Enter** no menu (não Espaço)
2. Luma deve entrar **parada**, sem esquivar
3. Vá até a Sucuri: ela avança rápido na sua direção
4. **Chegue perto** — cabeçada imediata, 0,35 s de aviso
5. **Espere o bote** e esquive: nos 2 s seguintes a barra do HUD muda para
   **VULNERÁVEL** e o golpe entra com ×3
6. **Bata fora da janela** — escudo, anel branco, dano zero

## O que testar e me responder

- [ ] Luma entra no jogo parada, sem esquiva acidental?
- [ ] Confirma com Enter/clique sem dificuldade?
- [ ] A Sucuri agora dá medo em vez de pena?
- [ ] A cabeçada de perto é justa (0,35 s)?
- [ ] Dá para perceber a hora de atacar (janela VULNERÁVEL)?
- [ ] O escudo ao bloquear fica claro?

## Validação

```
test_e01.gd  20 · test_e02  27 · test_e03  17 · test_e04  17
test_e05.gd  21 · test_e06  27 · test_e07  28 · test_e08  49
test_e09.gd  43
== TUDO VERDE ==  (249 verificações)
```

Novas verificações: golpe fora da janela **bloqueado** (0 de dano), aviso de
bloqueio disparado, velocidade de observação, ataque rápido disparando a 30 px,
telegrafia curta de 0,35 s, e a cabeçada acertando quem está colado.
