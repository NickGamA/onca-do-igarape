extends Node2D
## Mundo de uma fase (E13)
##
## Cada fase é um mapa de texto próprio, montado pelo mesmo gerador de tiles.
## A forma como o mapa é escrito é o que distingue as três áreas do jogo:
##
##   FASE 1 — Margens de um rio. Água rasa e profunda atravessando a cena,
##            margem seca e solo argiloso nas bordas. É o tutorial do nado:
##            a água funda BARRA enquanto a habilidade não existe.
##
##   FASE 2 — Galhos e mata. O chão é dominado por raízes e vegetação alta,
##            com um córrego estreito. Aqui a esquiva é conquistada e a
##            Sucuri é enfrentada.
##
##   FASE 3 — Lago central. Água profunda ocupa o meio e as raízes são as
##            únicas passagens. O Colosso se esconde na água funda e as
##            raízes quebram sob o ataque de área.
##
## Por que mapa de texto e não TileMap editado à mão: o nível precisa ser
## legível e revisável por quem não abre o editor do Godot. Uma linha de
## texto é o desenho da fase em ASCII — dá para discutir e corrigir aqui.
##
## Símbolos:
##   .  margem seca     ,  solo argiloso    ~  água rasa
##   #  água profunda   R  raiz             m  macrófita
##   T  tronco/galho    V  vegetação alta   X  parede (fora do mapa)

const MAPAS := {
	1: [
		"XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX",
		"X..............................X",
		"X....,,,,,,,,,,,,,,,,,,,,,,,,..X",
		"X....,VV,,,,,,,,,,,,,,,,,V,,,,.X",
		"X....,,,,R,,,,,,,,R,,,,,,,,,,,,X",
		"X...RRR~~~,,~~~,,,,,,,,~~,,,,,XX",
		"X...,,,~~~,,~~~,,,,,,,,~~,,,,,,X",
		"X...,,,~~~,,~~~,,,,,,,,~~,,,,,,X",
		"X...,,,,,,,,,,,,,,,,,,,,,,,,,,.X",
		"X....,,,,,,~~~~~~~~~~~,,,,,,,,,X",
		"X....,,,,,,~~~~m~~~~~~,,,,,,,,,X",
		"X....,,,,,m~~#######~~,,,,,,,,,X",
		"X....,,,,,,~~#######~~,,,,,,,,,X",
		"X....,,,,,,~~~~~~~~~~~,,,,,,,,,X",
		"X....,,,,,,~~~~~~~~~~~,,,,,,,,,X",
		"X....,,,,,,,,,,,,,,,,,,,,,,,,,,X",
		"X.....VV,,,,,,,,,,,,,,,,,V,,,,.X",
		"X..............................X",
		"XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX",
	],
	2: [
		"XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX",
		"X..............................X",
		"X....TT,,TT,,TT,,TT,,TT,,TT,...X",
		"X....VV,,,,V,,,V,,,V,,,V,,VVV..X",
		"X....,,,,,,,,,,,,,,,,,,,,,,....X",
		"X..TT,,,,,,,~~~,,,,,,~~~,,,TT..X",
		"X..TT,,,,,,,~~~,,,,,,~~~,,,TT..X",
		"X....,,,,,,,,,,,,,,,,,,,,,,....X",
		"X....TT,,TT,,,,,,,,,,TT,,TT,...X",
		"X....VV,,,,,,,,,,,,,,,,,VVV....X",
		"X....,,,,,,,,,,,,,,,,,,,,,,,,,.X",
		"X....TT,,,,,,##########,,,TTT..X",
		"X....TT,,,,,,##########,,,TTT..X",
		"X....,,,,,,,,,,,,,,,,,,,,,,,,,.X",
		"X....VV,,,,,TT,,,,,,,,TT,,,VV..X",
		"X....,,,,,,,TT,,,,,,,,TT,,,....X",
		"X..............................X",
		"XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX",
	],
	3: [
		"XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX",
		"X..............................X",
		"X....,,,,,,,~~~~~~~~~,,,,,,,,,.X",
		"X....,,RR,,,~~~~~~~,,,,RR,,,,,.X",
		"X....,,,,,,,~~~~~,,,,,,,,,,,,,.X",
		"X....,,,,,,,,~~~~,,,,,,,,,,,,,.X",
		"X....,,,,,,,,~~~~,,,,,RR,,,,,,.X",
		"X....,,,,,,,,####,,,,,,,,,,,,,.X",
		"X....,,,,,,,,####,,,,,,,,,,,,,.X",
		"X....,,,,RR,,####,,,,,,,,,,,,,.X",
		"X....,,,,,,,,####,,,,,,,,,,,,,.X",
		"X....,,,,,,,,####,,,,,,,,RR,,,.X",
		"X....,,,,,,,,~~~~,,,,,,,,,,,,,.X",
		"X....,,,,,,,,~~~~,,,,,,,,,,,,,.X",
		"X....,,,,,,,~~~~~~,,,,RR,,,,,,.X",
		"X....,,,,,,,~~~~~~~,,,,,,,,,,,.X",
		"X....,,,,,,,~~~~~~~~~,,,,,,,,,.X",
		"X..............................X",
		"XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX",
	],
}

## índice de cada caractere no atlas (ordem de genesis_tiles.py)
const ATLAS := {
	".": Vector2i(0, 0),
	",": Vector2i(1, 0),
	"~": Vector2i(2, 0),
	"#": Vector2i(3, 0),
	"R": Vector2i(4, 0),
	"m": Vector2i(5, 0),
	"T": Vector2i(4, 0),   # tronco reaproveita a raiz: é madeira
	"V": Vector2i(1, 0),   # vegetação alta é marcada em nó separado
	"X": Vector2i(3, 0),
}

## O que cada caractere significa para o meio (natacao.gd):
const MEIO := {
	".": 0, ",": 0, "R": 0, "T": 0, "V": 0, "X": 0,
	"~": 1, "m": 1,
	"#": 2,
}

## Caracteres onde Luma NÃO consegue ficar de pé sem nado.
const RASA := ["~", "m", "~"]
const PROFUNDA := ["#"]

const LADO := 32

## Altura em tiles. Serve para o mundo saber onde termina.
var altura: int = 0
var largura: int = 0

## Vivas: normal, com galhos, ou lago. Muda a cor de fundo do nível.
var estilo: String = "rio"

## Qual mapa foi montado. As consultas de meio precisam dele.
var _fase_de_montagem: int = 1


func montar(fase: int, tm: TileMapLayer) -> void:
	_fase_de_montagem = fase
	var mapa: PackedStringArray = MAPAS.get(fase, MAPAS[1])
	altura = mapa.size()
	largura = mapa[0].length()
	estilo = {1: "rio", 2: "galhos", 3: "lago"}.get(fase, "rio")

	if tm == null:
		push_warning("Mundo: TileMapLayer ausente")
		return
	if tm.tile_set == null or tm.tile_set.get_source_count() == 0:
		push_error("Mundo: TileSet sem fonte")
		return

	tm.clear()
	for y in altura:
		var linha: String = mapa[y]
		for x in linha.length():
			var c: String = linha[x]
			var coord: Vector2i = ATLAS.get(c, ATLAS["."])
			tm.set_cell(Vector2i(x, y), 0, coord)
	print("Mundo fase %d montado: %d x %d tiles (%s)" %
			[fase, largura, altura, estilo])


## Mantém um corpo dentro do mapa.
##
## Os tiles de borda ('X') não têm colisão — a água deixou de ser parede na
## E07 e nenhum tile tem colisão hoje. Sem esta trava, Luma sai do mapa andando
## e o mundo acaba em chão invisível.
func limitar(posicao: Vector2, margem: float = 10.0) -> Vector2:
	var mapa: PackedStringArray = MAPAS.get(_fase_de_montagem, MAPAS[1])
	if mapa.is_empty():
		return posicao
	var l: float = float(mapa[0].length() * LADO)
	var a: float = float(mapa.size() * LADO)
	return Vector2(
		clampf(posicao.x, margem, l - margem),
		clampf(posicao.y, margem, a - margem))


func mapa_de(fase: int) -> PackedStringArray:
	return MAPAS.get(fase, MAPAS[1])


## Em que meio está uma posição global. 0 = terra, 1 = água rasa, 2 = profunda.
func meio_em(posicao_global: Vector2) -> int:
	var c := caractere_em(posicao_global)
	return int(MEIO.get(c, 0))


func caractere_em(posicao_global: Vector2) -> String:
	var x := int(floor(posicao_global.x / float(LADO)))
	var y := int(floor(posicao_global.y / float(LADO)))
	return caractere_no_tile(x, y)


func caractere_no_tile(x: int, y: int) -> String:
	var mapa: PackedStringArray = MAPAS.get(_fase_de_montagem, MAPAS[1])
	if y < 0 or y >= mapa.size():
		return ""
	var linha: String = mapa[y]
	if x < 0 or x >= linha.length():
		return ""
	return linha[x]

