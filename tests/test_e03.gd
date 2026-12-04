extends SceneTree
## Teste da E03: cenário em TileMapLayer e colisão da água.

var falhas: Array[String] = []
var ok: int = 0


func _checar(cond: bool, desc: String) -> void:
	if cond:
		ok += 1
		print("  OK    ", desc)
	else:
		falhas.append(desc)
		print("  FALHA ", desc)


func _init() -> void:
	print("=== Teste E03: Margem Alta ===")

	var auto = load("res://tests/_auto.gd")
	auto.instalar_e_liberar_tudo(self)

	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var tm = main.get_node_or_null("TileMapLayer")
	_checar(tm != null, "TileMapLayer existe")
	if tm == null:
		_finalizar(); return

	_checar(tm.tile_set != null, "TileSet atribuído")
	_checar(tm.tile_set.get_source_count() == 1, "1 fonte de tiles")

	# E13: o mapa mudou de 30x17 (área de teste da E03) para o mapa da fase 1
	# (32x19). A asserção passa a conferir que TODAS as células do mapa atual
	# estão preenchidas, sem fixar um tamanho que muda a cada fase.
	var mundo = main.get_node_or_null("Mundo")
	var esperado = 32 * 19
	if mundo and mundo.has_method("mapa_de"):
		var mapa = mundo.mapa_de(1)
		esperado = mapa.size() * mapa[0].length()
	var usados: Array = tm.get_used_cells()
	_checar(usados.size() == esperado,
			"todas as %d células preenchidas (obtido %d)" % [esperado, usados.size()])

	# tipos de tile presentes
	var tipos := {}
	for c in usados:
		var coord = tm.get_cell_atlas_coords(c)
		tipos[coord] = tipos.get(coord, 0) + 1
	_checar(tipos.has(Vector2i(2, 0)), "água rasa presente (%d)" % tipos.get(Vector2i(2, 0), 0))
	_checar(tipos.has(Vector2i(3, 0)), "água profunda presente (%d)" % tipos.get(Vector2i(3, 0), 0))
	_checar(tipos.has(Vector2i(4, 0)), "raiz presente (%d)" % tipos.get(Vector2i(4, 0), 0))
	# macrófita: a fase 1 não usa o caractere 'm', então o tile pode não estar
	# no mapa. O que importa é o atlas OFERECER o tipo, não o mapa usar.
	_checar(tm.tile_set.get_source(0).get_tiles_count() >= 6,
			"atlas oferece os 6 tipos de terreno")

	# colisão: A REGRA MUDOU NA E07.
	# Na E03 a água era parede; a partir da E07 ela é passagem e quem trata o
	# meio é o nó Natacao do Player. O teste foi atualizado junto com a regra,
	# e não removido: ele continua garantindo que nenhum tile de água voltou a
	# ganhar colisão por acidente — o que travaria a natação.
	var src = tm.tile_set.get_source(0)
	for coord in [Vector2i(2, 0), Vector2i(3, 0)]:
		var dados_agua = src.get_tile_data(coord, 0)
		var polis = dados_agua.get_collision_polygons_count(0)
		_checar(polis == 0, "água %s é passagem, sem colisão (%d)" % [coord, polis])

	# e o nível tem de saber responder o meio de qualquer posição
	var nivel = main.get_node("Mundo")
	_checar(nivel.has_method("meio_em"), "nível expõe meio_em() para a natação")

	var dados_terra = src.get_tile_data(Vector2i(0, 0), 0)
	_checar(dados_terra.get_collision_polygons_count(0) == 0, "margem seca NÃO bloqueia (passa por cima)")

	# o player está sobre terra, não sobre água
	var pl = main.get_node("Player")
	var celula = tm.local_to_map(tm.to_local(pl.global_position))
	var coord_player = tm.get_cell_atlas_coords(celula)
	_checar(coord_player != Vector2i(2, 0) and coord_player != Vector2i(3, 0),
			"Luma começa em terra firme (tile %s)" % coord_player)

	# andar para cima deve bater na água
	var y0 = pl.global_position.y
	Input.action_press("move_up")
	for i in 60:
		await physics_frame
	Input.action_release("move_up")
	for i in 20:
		await physics_frame
	var subiu = y0 - pl.global_position.y
	_checar(subiu > 8.0, "andou para cima %.0f px" % subiu)
	_checar(subiu < 120.0, "parou antes de atravessar a água (limite do tilemap)")

	# limites da sala continuam funcionando
	var cam = pl.get_node("Camera2D")
	_checar(cam.limit_right > cam.limit_left, "limites de câmera preservados")
	_checar(main.get_node("HUD") != null, "HUD preservado da E02")

	_finalizar()


func _finalizar() -> void:
	print("")
	print("=== RESULTADO: %d ok, %d falhas ===" % [ok, falhas.size()])
	if not falhas.is_empty():
		for f in falhas: print("  - ", f)
		quit(1)
	else:
		print("  Todos os testes passaram.")
		quit(0)
