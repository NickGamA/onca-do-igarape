extends SceneTree
## Teste da E06: camuflagem.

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
	print("=== Teste E06: Camuflagem ===")

	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var pl = main.get_node("Player")
	var cam = pl.get_node("Camuflagem")
	var vit = pl.get_node("Vitals")
	var cb = pl.get_node("Combate")
	var sent = main.get_node("Sentinela")
	var spr = pl.get_node("AnimatedSprite2D")

	_checar(cam != null, "nó Camuflagem existe")
	_checar(not cam.camuflada, "começa visível")
	_checar(is_equal_approx(spr.modulate.a, 1.0), "sprite opaco no início (%.2f)" % spr.modulate.a)

	# --- ativar ---
	vit.folego = vit.folego_maximo
	var folego0 = vit.folego
	Input.action_press("toggle_camouflage")
	await physics_frame
	Input.action_release("toggle_camouflage")
	await physics_frame

	_checar(cam.camuflada, "ativa com o toggle")
	_checar(vit.folego < folego0, "drena fôlego ao ativar (%.1f → %.1f)" % [folego0, vit.folego])

	# espera a transição de visibilidade
	for i in 30:
		await physics_frame
	_checar(cam.visibilidade > 0.9, "transição completa (%.2f)" % cam.visibilidade)
	_checar(spr.modulate.a < 0.25, "sprite fica quase transparente (%.2f)" % spr.modulate.a)

	# --- drenagem contínua ---
	var f1 = vit.folego
	for i in 30:
		await physics_frame
	_checar(vit.folego < f1, "fôlego continua caindo (%.1f → %.1f)" % [f1, vit.folego])

	# --- sentinela NÃO vê camuflada ---
	sent.global_position = pl.global_position + Vector2(40, 0)
	sent._direcao = Vector2.LEFT
	await physics_frame
	_checar(not sent.jogador_visivel, "sentinela não vê Luma camuflada mesmo de frente")

	# --- atacar revela ---
	pl.direcao_olhar = Vector2.RIGHT
	Input.action_press("quick_attack")
	await physics_frame
	Input.action_release("quick_attack")
	await physics_frame
	_checar(not cam.camuflada, "atacar revela na hora")

	for i in 40:
		await physics_frame
	_checar(spr.modulate.a > 0.8, "sprite volta a ficar opaco (%.2f)" % spr.modulate.a)

	# --- esquivar também revela ---
	vit.folego = vit.folego_maximo
	for i in 40:
		await physics_frame
		if not cb.ocupado: break
	Input.action_press("toggle_camouflage")
	await physics_frame
	Input.action_release("toggle_camouflage")
	for i in 20:
		await physics_frame
	_checar(cam.camuflada, "camufla de novo")

	Input.action_press("dodge_roll")
	await physics_frame
	Input.action_release("dodge_roll")
	await physics_frame
	_checar(not cam.camuflada, "esquivar revela na hora")

	# --- fôlego acabando desativa sozinho ---
	for i in 90:
		await physics_frame
		if not cb.ocupado: break
	vit.folego = 30.0
	await physics_frame

	var interrompeu := [false]
	cam.camuflagem_interrompida.connect(func(): interrompeu[0] = true)
	Input.action_press("toggle_camouflage")
	await physics_frame
	Input.action_release("toggle_camouflage")
	for i in 20:
		await physics_frame
	_checar(cam.camuflada, "camufla com 30 de fôlego")

	# drena 17/s: 30 de fôlego acaba em ~1,8 s = ~110 frames
	for i in 200:
		await physics_frame
		if not cam.camuflada:
			break
	_checar(not cam.camuflada, "desativa sozinha quando o fôlego acaba (restou %.1f)" % vit.folego)
	_checar(interrompeu[0], "emite sinal de interrupção por fôlego")

	# --- sem fôlego mínimo, não entra ---
	vit.folego = 5.0
	await physics_frame
	Input.action_press("toggle_camouflage")
	await physics_frame
	Input.action_release("toggle_camouflage")
	await physics_frame
	_checar(not cam.camuflada, "não entra com fôlego abaixo do mínimo (5.0)")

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
