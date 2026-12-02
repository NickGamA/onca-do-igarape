# Etapa E03 — Margem Alta

Projeto Godot 4.7.2 · continua a partir da E02

## O que esta etapa adiciona

- **TileMapLayer** com 6 tipos de terreno de 32×32 na paleta oficial
- **Colisão na água**: água rasa e profunda bloqueiam a passagem (o nado é a E07)
- **Raízes** como caminho transponível sobre o terreno firme
- **Macrófitas** como zona de camuflagem futura (E06)
- Nível montado a partir de um mapa de texto, editável sem abrir o editor

## O mapa

O nível é 30×17 tiles (960×544 px). A legenda fica no topo do
`scripts/world/nivel.gd`:

```
.  margem seca      ,  solo argiloso
~  água rasa        #  água profunda
R  raiz             m  macrófita
```

Para mudar o nível, edite as strings do `MAPA` e aperte F5. Não precisa
mexer no editor nem no TileMapLayer.

## Como testar no jogo

1. Importe e aperte **F5**
2. A Luma começa na faixa marrom central (terra firme)
3. Ande para cima ou para baixo — ela **para na beira da água**
4. Ande até uma raiz — ela passa por cima normalmente
5. Confira que a câmera para nas bordas e o HUD continua funcionando

## O que testar e me responder

- [ ] A Luma parou na beira da água em vez de entrar?
- [ ] Dá para atravessar pelas raízes?
- [ ] Os tiles estão legíveis como água, terra e raiz, ou parece tudo mancha?
- [ ] O contraste entre água rasa e profunda está claro?
- [ ] O mapa é grande o bastante, ou ficou apertado?

## Bugs encontrados pelos testes (e corrigidos)

1. **TileSet com coordenadas em pixels.** Eu escrevi `32:0/0`, `64:0/0` no `.tres`.
   O formato do Godot usa **coordenadas em unidades de tile** (`1:0`, `2:0`), não em
   pixels. O projeto abria com o TileSet vazio e o nível não montava.
2. **Nó `Nivel` criado como `Node`** quando o script herdava de `Node2D`. O Godot
   recusa atribuir script de um tipo a objeto de outro.
3. **Mapa com 511 células em vez de 510** — uma linha do mapa tinha 31 caracteres
   em vez de 30. Isso silenciosamente deslocava o nível uma célula e ia causar
   buraco no cenário no canto da tela.

Nenhum dos três apareceria lendo o arquivo. Os três apareceram ao rodar.

## Validação automatizada

```
tools/godot/run.sh --headless --path projects/onca-do-igarape -s tests/test_e03.gd
```

**15 verificações, 15 aprovadas.** Cobre: TileSet atribuído, 510 células preenchidas,
os 4 tipos de terreno presentes, água rasa com polígono de colisão, margem seca sem
colisão, Luma começando em terra firme, Luma andando para cima e **parando antes
de atravessar a água**, e a preservação da câmera e do HUD da E02.

## Arquivos desta etapa

```
assets/tiles/tile_*.png          (6 tiles novos)
assets/tiles/atlas_terreno.png   (atlas 192×32)
assets/tiles/terreno.tres        (TileSet com colisão na água)
scripts/world/nivel.gd           (novo — monta o nível)
scenes/main.tscn                 (TileMapLayer substitui o fundo de teste)
tests/test_e03.gd                (novo)
```
