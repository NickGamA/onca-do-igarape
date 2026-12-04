extends SceneTree
## Teste automatizado da E01. Roda headless:
##   godot --headless --path . -s tests/test_e01.gd
## Verifica o que o olho humano verificaria, mas sem depender de olho humano.

var falhas: Array[String] = []
var ok: int = 0


func _checar(cond: bool, descricao: String) -> void:
	if cond:
		ok += 1
		print("  OK    ", descricao)
	else:
		falhas.append(descricao)
		print("  FALHA ", descricao)


func _init() -> void:
	print("=== Teste E01: Luma anda ===")

	# 1. cena principal carrega
	var cena := load("res://scenes/main.tscn")
	_checar(cena != null, "main.tscn carrega")
	if cena == null:
		_finalizar()
		return

	var main = cena.instantiate()
	root.add_child(main)
	await process_frame

	# 2. player existe e é CharacterBody2D
	var player = main.get_node_or_null("Player")
	_checar(player != null, "nó Player existe")
	if player == null:
		_finalizar()
		return
	_checar(player is CharacterBody2D, "Player é CharacterBody2D")

	# 3. colisão 24x18
	var col = player.get_node_or_null("CollisionShape2D")
	_checar(col != null, "CollisionShape2D existe")
	if col and col.shape:
		var tam = col.shape.size
		_checar(tam == Vector2(24, 18), "colisão é 24x18 (obtido: %s)" % tam)

	# 4. sprite com as 8 animações
	var spr = player.get_node_or_null("AnimatedSprite2D")
	_checar(spr != null, "AnimatedSprite2D existe")
	if spr and spr.sprite_frames:
		var esperadas := []
		for e in ["idle", "walk"]:
			for d in ["south", "north", "east", "west"]:
				esperadas.append("%s_%s" % [e, d])
		var achadas: PackedStringArray = spr.sprite_frames.get_animation_names()
		var faltando := []
		for a in esperadas:
			if not (a in achadas):
				faltando.append(a)
		_checar(faltando.is_empty(), "8 animações presentes (faltando: %s)" % [faltando])
		# frames por animação
		var walk_n = spr.sprite_frames.get_frame_count("walk_south")
		# Antes eram 2 quadros provisórios; agora são as animações reais do
		# PixelLab (walk = 8). O teste exige um ciclo, não um número fixo.
		_checar(walk_n >= 4, "walk_south tem ciclo de verdade (obtido: %d)" % walk_n)

	# 5. y_sort ligado no player
	# (a árvore de teste da E01 saiu na E03, quando o cenário virou TileMap —
	#  ela seguia o Player e apareceu como bug na revisão visual da E03)
	_checar(player.y_sort_enabled, "y_sort ligado no Player")

	# 6. câmera com suavização
	var cam = player.get_node_or_null("Camera2D")
	_checar(cam != null, "Camera2D existe")
	if cam:
		_checar(cam.position_smoothing_enabled, "suavização da câmera ligada")

	# 7. simulação de movimento: injeta input e confere deslocamento
	var pos_inicial: Vector2 = player.global_position
	var acao_original := InputMap.has_action("move_right")
	_checar(acao_original, "ação move_right existe no InputMap")

	# simula 30 frames andando para a direita
	Input.action_press("move_right")
	var anim_durante := ""
	for i in 30:
		await physics_frame
		if i == 20 and spr:
			anim_durante = spr.animation
	Input.action_release("move_right")
	await physics_frame

	var deslocou: float = player.global_position.x - pos_inicial.x
	_checar(deslocou > 5.0, "andou para a direita (%.1f px em 30 frames)" % deslocou)

	# 8. a animação durante o movimento era walk_east
	_checar(anim_durante == "walk_east", "animação durante o movimento: walk_east (obtido: %s)" % anim_durante)

	# 9. parar solta a velocidade
	for i in 40:
		await physics_frame
	_checar(player.velocity.length() < 1.0, "parou ao soltar a tecla (vel %.2f)" % player.velocity.length())

	# 10. input das 11 ações
	var acoes := ["move_up", "move_down", "move_left", "move_right", "quick_attack",
			"charged_attack", "dodge_roll", "toggle_camouflage", "interact",
			"toggle_skills", "ui_cancel"]
	var ausentes := []
	for a in acoes:
		if not InputMap.has_action(a):
			ausentes.append(a)
	_checar(ausentes.is_empty(), "11 ações do InputMap (faltando: %s)" % [ausentes])

	# 11. configurações de projeto
	var vw = ProjectSettings.get_setting("display/window/size/viewport_width")
	var vh = ProjectSettings.get_setting("display/window/size/viewport_height")
	_checar(vw == 640 and vh == 360, "viewport 640x360 (obtido %sx%s)" % [vw, vh])
	var filtro = ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter")
	_checar(filtro == 0, "filtro Nearest (obtido %s)" % filtro)
	var stretch = ProjectSettings.get_setting("display/window/stretch/mode")
	# MUDOU NA E09: "viewport" -> "canvas_items". Com viewport, a UI é
	# rasterizada em 640x360 e ampliada, e o TEXTO sai borrado no menu. Com
	# canvas_items a UI desenha na resolução real (texto nítido) e o snap 2D
	# mantém os sprites em pixel inteiro. A resolução lógica segue 640x360.
	_checar(stretch == "canvas_items",
			"stretch mode canvas_items para texto nítido (obtido %s)" % stretch)
	_checar(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_transforms_to_pixel") == true,
			"snap 2D ligado (sprites em pixel inteiro)")

	_finalizar()


func _finalizar() -> void:
	print("")
	print("=== RESULTADO: %d ok, %d falhas ===" % [ok, falhas.size()])
	if not falhas.is_empty():
		for f in falhas:
			print("  - ", f)
		quit(1)
	else:
		print("  Todos os testes passaram.")
		quit(0)
