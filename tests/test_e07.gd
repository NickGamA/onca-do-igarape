extends SceneTree
## Teste da E07: natação.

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
	print("=== Teste E07: Natação ===")

	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var pl = main.get_node("Player")
	var nat = pl.get_node("Natacao")
	var vit = pl.get_node("Vitals")
	var nivel = main.get_node("Nivel")

	_checar(nat != null, "nó Natacao existe")
	_checar(nivel.has_method("meio_em"), "nível sabe responder o meio")

	# --- o mapa informa o meio certo ---
	# terra: linha 7 do mapa é toda vírgula
	_checar(nivel.meio_em(Vector2(320, 240)) == 0, "terra reconhecida (meio 0)")
	# água rasa: linha 2 tem '~'
	_checar(nivel.meio_em(Vector2(320, 80)) == 1, "água rasa reconhecida (meio 1)")
	# água profunda: linha 0 é '#'
	_checar(nivel.meio_em(Vector2(320, 10)) == 2, "água profunda reconhecida (meio 2)")

	# --- terra: sem drenagem ---
	pl.global_position = Vector2(320, 240)
	vit.folego = vit.folego_maximo
	await physics_frame
	_checar(nat.meio == 0, "Luma em terra: meio 0")
	var f0 = vit.folego
	for i in 30:
		await physics_frame
	_checar(absf(vit.folego - f0) < 6.0,
			"em terra o fôlego não drena (%.1f → %.1f)" % [f0, vit.folego])

	# --- água rasa: drena pouco ---
	pl.global_position = Vector2(320, 80)
	await physics_frame
	await physics_frame
	_checar(nat.meio == 1, "Luma em água rasa: meio 1")
	_checar(nat.submerso, "submersa em água rasa")

	vit.folego = vit.folego_maximo
	await physics_frame
	f0 = vit.folego
	for i in 60:
		await physics_frame
	var gasto_raso = f0 - vit.folego
	print("    gasto em 60 frames de água rasa: %.1f" % gasto_raso)
	_checar(gasto_raso > 2.0, "água rasa drena fôlego (%.1f)" % gasto_raso)

	# --- água profunda: drena mais ---
	pl.global_position = Vector2(320, 20)
	await physics_frame
	await physics_frame
	_checar(nat.meio == 2, "Luma em água profunda: meio 2")

	vit.folego = vit.folego_maximo
	await physics_frame
	f0 = vit.folego
	for i in 60:
		await physics_frame
	var gasto_prof = f0 - vit.folego
	print("    gasto em 60 frames de água profunda: %.1f" % gasto_prof)
	_checar(gasto_prof > gasto_raso,
			"água profunda drena mais que rasa (%.1f > %.1f)" % [gasto_prof, gasto_raso])

	# --- velocidade cai na água ---
	pl.global_position = Vector2(320, 240)
	vit.folego = vit.folego_maximo
	await physics_frame
	await physics_frame
	_checar(is_equal_approx(nat.fator_velocidade(), 1.0), "fator em terra = 1.0")

	pl.global_position = Vector2(320, 80)
	await physics_frame
	await physics_frame
	_checar(nat.fator_velocidade() < 1.0 and nat.fator_velocidade() > 0.5,
			"fator em água rasa = %.2f" % nat.fator_velocidade())

	pl.global_position = Vector2(320, 20)
	await physics_frame
	await physics_frame
	_checar(nat.fator_velocidade() < 0.6,
			"fator em água profunda = %.2f" % nat.fator_velocidade())

	# --- sinal de entrada e saída ---
	var entrou := [false]
	var saiu := [false]
	nat.entrou_na_agua.connect(func(): entrou[0] = true)
	nat.saiu_da_agua.connect(func(): saiu[0] = true)

	pl.global_position = Vector2(320, 240)
	await physics_frame
	await physics_frame
	pl.global_position = Vector2(320, 80)
	await physics_frame
	await physics_frame
	_checar(entrou[0], "sinal entrou_na_agua emitido")

	pl.global_position = Vector2(320, 240)
	await physics_frame
	await physics_frame
	_checar(saiu[0], "sinal saiu_da_agua emitido")

	# --- Luma consegue ATRAVESSAR a água agora ---
	pl.global_position = Vector2(320, 240)
	vit.folego = vit.folego_maximo
	await physics_frame
	Input.action_press("move_up")
	var y0 = pl.global_position.y
	for i in 120:
		await physics_frame
	Input.action_release("move_up")
	var subiu = y0 - pl.global_position.y
	print("    subiu %.1f px em direção à água" % subiu)
	_checar(subiu > 40.0, "Luma entra na água andando (%.1f px)" % subiu)
	_checar(pl.global_position.y < 200.0, "chegou à faixa de água (y=%.0f)" % pl.global_position.y)

	# --- fôlego zerado não mata ---
	pl.global_position = Vector2(320, 20)
	await physics_frame
	vit.folego = 1.0
	var vida0 = vit.vida
	for i in 90:
		await physics_frame
	_checar(vit.vida == vida0, "fôlego zerado na água não tira vida (vida %d)" % vit.vida)
	_checar(vit.folego <= 1.0, "fôlego foi a zero (%.1f)" % vit.folego)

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
