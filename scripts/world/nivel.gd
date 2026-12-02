extends Node2D
## Gerador do nível de teste (E03)
##
## Monta o TileMapLayer a partir de um mapa de texto, para o nível ser editável
## sem abrir o editor do Godot. Cada caractere é um tile de 32x32:
##
##   .  margem seca       ,  solo argiloso
##   ~  água rasa         #  água profunda
##   R  raiz              m  macrófita
##
## Água profunda e água rasa bloqueiam a passagem nesta etapa: o nado chega
## na E07. Isso obriga o jogador a usar as raízes e as faixas de terra.

const MAPA: PackedStringArray = [
	"##############################",
	"#~~~~~~~~~~~~~~~~~~~~~~~~~~~~#",
	"#~~~~mmmm~~~~~~R~~~~~~~~~~~~~#",
	"#~~~mmm~~~~~~~~~~~~~~~~~~~~~~#",
	"#~~~~~~~~~~~~~~~~~~~~~~~~~~~~#",
	"#~~~~~~~~~~~R~~~~~~~~~~~~~~~~#",
	"#,,,,,,,,,,,,,,,,,,,,,,,,,,,,#",
	"#,,,,,,,,,,,,,,,,,,,,,,,,,,,,#",
	"#,,R,,,,,,,,,,,,,,,,,,,,,,,,,#",
	"#,,,,,,,,,,,,,,,,,,,,,,,,,,,,#",
	"#,,,,,,,,,,,,,,,,,,,,,,,,,,,,#",
	"#,,,,,,,,,,,,,,,,,,,R,,,,,,,,#",
	"#,,,,,,,,,,,,,,,,,,,,,,,,,,,,#",
	"#,,,,,,,,,,,,,,,,,,,,,,,,,,,,#",
	"#~~~~~~~~~~~~~~~~~~~~~~~~~~~~#",
	"#~~~~~~~~~~~~~~~~~~~~~~~~~~~~#",
	"##############################",
]

## índice de cada caractere no atlas (ordem de genesis_tiles.py)
const ATLAS := {
	".": Vector2i(0, 0),
	",": Vector2i(1, 0),
	"~": Vector2i(2, 0),
	"#": Vector2i(3, 0),
	"R": Vector2i(4, 0),
	"m": Vector2i(5, 0),
}

## Caracteres que bloqueiam a passagem nesta etapa.
const BLOQUEIA := ["~", "#"]

@export var tilemap_path: NodePath = ^"../TileMapLayer"

func _ready() -> void:
	var tm := get_node_or_null(tilemap_path) as TileMapLayer
	if tm == null:
		push_warning("Nivel: TileMapLayer não encontrado em %s" % tilemap_path)
		return
	_montar(tm)


func _montar(tm: TileMapLayer) -> void:
	var fontes := tm.tile_set.get_source_count()
	if fontes == 0:
		push_error("Nivel: TileSet sem nenhuma fonte")
		return

	for y in MAPA.size():
		var linha := MAPA[y]
		for x in linha.length():
			var c := linha[x]
			var coord: Vector2i = ATLAS.get(c, ATLAS["."])
			tm.set_cell(Vector2i(x, y), 0, coord)
	print("Nivel: %d x %d tiles montados" % [MAPA[0].length(), MAPA.size()])
