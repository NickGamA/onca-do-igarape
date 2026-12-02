extends SceneTree
## Teste automatizado da E02: câmera com limites e HUD.
##   tools/godot/run.sh --headless --path projects/onca-do-igarape -s tests/test_e02.gd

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
	print("=== Teste E02: câmera e HUD ===")

	var cena := load("res://scenes/main.tscn")
	_checar(cena != null, "main.tscn carrega")
	if cena == null:
		_finalizar()
		return

	var main = cena.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	# --- câmera ---
	var cam = main.get_node_or_null("Player/Camera2D")
	_checar(cam != null, "Camera2D existe")
	if cam:
		_checar(cam.limit_right > cam.limit_left, "limites horizontais definidos (%d..%d)" % [cam.limit_left, cam.limit_right])
		_checar(cam.limit_bottom > cam.limit_top, "limites verticais definidos (%d..%d)" % [cam.limit_top, cam.limit_bottom])
		_checar(cam.limit_smoothed, "limites com suavização")
		_checar(cam.position_smoothing_enabled, "posição com suavização")
		# os limites devem casar com a área exportada na Sala
		_checar(cam.limit_left == int(main.area_origem.x), "limit_left = origem da sala")
		_checar(cam.limit_right == int(main.area_origem.x + main.area_tamanho.x), "limit_right = origem + largura")

	# --- vitais ---
	var vitais = main.get_node_or_null("Player/Vitals")
	_checar(vitais != null, "nó Vitals existe no Player")
	if vitais == null:
		_finalizar()
		return
	_checar(vitais.vida == 3 and vitais.vida_maxima == 3, "vida começa em 3/3")
	_checar(is_equal_approx(vitais.folego, vitais.folego_maximo), "fôlego começa cheio")

	# --- HUD escuta os sinais ---
	var hud = main.get_node_or_null("HUD")
	_checar(hud != null, "HUD existe")
	if hud == null:
		_finalizar()
		return
	_checar(hud is CanvasLayer, "HUD é CanvasLayer")
	_checar(hud.layer == 10, "HUD em camada acima do jogo (layer 10)")

	await process_frame
	var des = hud.get_node_or_null("Desenho")
	_checar(des != null, "nó Desenho existe dentro do HUD")
	_checar(des.vida == 3, "HUD recebeu a vida inicial (obtido %d)" % des.vida)

	# --- dano reflete no HUD ---
	vitais.receber_dano(1)
	await process_frame
	_checar(vitais.vida == 2, "vida caiu para 2")
	_checar(des.vida == 2, "HUD atualizou a vida para 2 (obtido %d)" % des.vida)

	# --- fôlego: gastar e recuperar ---
	var antes: float = vitais.folego
	var gastou: bool = vitais.gastar_folego(30.0)
	_checar(gastou, "gastou 30 de fôlego")
	await process_frame
	_checar(des.folego < antes, "HUD refletiu o gasto de fôlego (%.1f)" % des.folego)

	# não deve recuperar enquanto bloqueado
	var travado: float = vitais.folego
	for i in 10:
		await process_frame
	_checar(is_equal_approx(vitais.folego, travado), "fôlego não recupera enquanto gastando")

	vitais.liberar_recuperacao()
	for i in 25:
		await process_frame
	_checar(vitais.folego > travado, "fôlego recupera após liberar (%.1f -> %.1f)" % [travado, vitais.folego])

	# --- gastar mais do que tem deve falhar ---
	var falhou: bool = not vitais.gastar_folego(9999.0)
	_checar(falhou, "não deixa gastar fôlego que não tem")

	# --- morte ---
	var morreu := [false]
	vitais.morreu.connect(func(): morreu[0] = true)
	vitais.receber_dano(99)
	await process_frame
	_checar(vitais.vida == 0, "vida chega a 0")
	_checar(morreu[0], "sinal de morte emitido")

	# --- invulnerabilidade (base para a esquiva da E05) ---
	var v2 = load("res://scripts/actors/vitals.gd").new()
	v2.vida = 3
	v2.receber_dano(1, true)
	_checar(v2.vida == 3, "dano ignorado quando invulnerável")
	v2.free()

	# --- HUD não quebra sem alvo ---
	var hud_sozinho = load("res://scenes/ui/hud.tscn").instantiate()
	root.add_child(hud_sozinho)
	await process_frame
	_checar(true, "HUD instancia sozinho sem crashar")
	hud_sozinho.queue_free()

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
