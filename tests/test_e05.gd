extends SceneTree
## Teste da E05: combate.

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
	print("=== Teste E05: Combate ===")

	var auto = load("res://tests/_auto.gd")
	auto.instalar_e_liberar_tudo(self)

	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var pl = main.get_node("Player")
	var cb = pl.get_node("Combate")
	var vit = pl.get_node("Vitals")
	var sent = main.get_node("Sentinela")

	_checar(cb != null, "nó Combate existe")
	_checar(vit.folego_maximo > 0.0, "fôlego existe (max %.0f)" % vit.folego_maximo)

	# --- ataque rápido custa fôlego e causa 1 de dano ---
	# posiciona Luma perto da sentinela
	pl.global_position = sent.global_position + Vector2(-20, 0)
	pl.direcao_olhar = Vector2.RIGHT
	await physics_frame

	var folego0 = vit.folego
	var vida0 = sent.vida
	Input.action_press("quick_attack")
	await physics_frame
	Input.action_release("quick_attack")
	await physics_frame

	_checar(vit.folego < folego0, "ataque rápido gasta fôlego (%.0f → %.0f)" % [folego0, vit.folego])
	_checar(cb.ocupado, "fica ocupado durante o ataque")

	# espera o golpe conectar
	for i in 40:
		await physics_frame
		if sent.vida < vida0:
			break
	_checar(sent.vida == vida0 - 1, "ataque rápido causa 1 de dano (vida %d → %d)" % [vida0, sent.vida])

	# espera terminar a recuperação
	for i in 60:
		await physics_frame
		if not cb.ocupado:
			break
	_checar(not cb.ocupado, "volta ao normal depois da recuperação")

	# --- ataque carregado causa mais dano ---
	# recupera fôlego
	vit.folego = vit.folego_maximo
	sent.vida = sent.vida_maxima
	await physics_frame

	pl.global_position = sent.global_position + Vector2(-20, 0)
	pl.direcao_olhar = Vector2.RIGHT
	vida0 = sent.vida

	# segura SEM soltar até carregar tudo
	Input.action_press("charged_attack")
	for i in 80:  # ~1.3 s > CARGA_MAXIMA (0.85 s)
		await physics_frame
	_checar(cb.carga >= 1.0, "carga chega a 1.0 enquanto segura (%.2f)" % cb.carga)
	_checar(cb._carregando, "continua em carga sem ter disparado")

	# A sentinela patrulhou durante a carga — reposiciono Luma no alvo antes
	# de soltar. (Era isso que fazia o golpe passar no vazio: o alvo andou.)
	pl.global_position = sent.global_position + Vector2(-20, 0)
	pl.direcao_olhar = Vector2.RIGHT
	await physics_frame

	# agora solta
	Input.action_release("charged_attack")
	await physics_frame
	_checar(cb._dano_do_golpe >= 4, "carregado no máximo tem dano 4 (obtido %d)" % cb._dano_do_golpe)

	for i in 60:
		await physics_frame
		if sent.vida < vida0:
			break
	_checar(sent.vida <= vida0 - 4, "carregado causa >= 4 de dano (%d → %d)" % [vida0, sent.vida])

	for i in 90:
		await physics_frame
		if not cb.ocupado:
			break

	# --- sem fôlego, não ataca ---
	vit.folego = 0.0
	await physics_frame
	var folego_antes = vit.folego
	Input.action_press("quick_attack")
	await physics_frame
	Input.action_release("quick_attack")
	await physics_frame
	_checar(not cb.ocupado, "sem fôlego não inicia ataque")
	_checar(vit.folego >= folego_antes, "fôlego não fica negativo (%.1f)" % vit.folego)

	# --- esquiva dá invulnerabilidade ---
	vit.folego = vit.folego_maximo
	await physics_frame
	_checar(not vit.esta_invencivel(), "não está invencível em repouso")

	var pos0 = pl.global_position
	Input.action_press("dodge_roll")
	await physics_frame
	Input.action_release("dodge_roll")
	await physics_frame
	_checar(vit.esta_invencivel(), "esquiva ativa invencibilidade")

	var vida_pl0 = vit.vida
	vit.receber_dano(1)
	_checar(vit.vida == vida_pl0, "dano é ignorado durante a esquiva (vida %d)" % vit.vida)

	for i in 40:
		await physics_frame
	var dist_esquiva: float = pl.global_position.distance_to(pos0)
	_checar(dist_esquiva > 80.0 and dist_esquiva < 100.0,
			"esquiva percorre ~92 px (obtido %.1f)" % dist_esquiva)
	_checar(not vit.esta_invencivel(), "invencibilidade termina")

	# dano normal funciona depois
	vit.receber_dano(1)
	_checar(vit.vida == vida_pl0 - 1, "dano volta a valer depois da esquiva (vida %d)" % vit.vida)

	# --- sentinela morre e solta o nó ---
	sent.vida = 1
	await physics_frame
	var morreu := [false]
	sent.morreu.connect(func(): morreu[0] = true)
	sent.receber_dano(1, Vector2.RIGHT)
	_checar(morreu[0], "sinal morreu é emitido")
	_checar(sent.estado == 3, "estado vira MORTO")

	for i in 60:
		await process_frame
	_checar(not is_instance_valid(sent) or sent.is_queued_for_deletion(), "inimigo é removido da cena")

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
