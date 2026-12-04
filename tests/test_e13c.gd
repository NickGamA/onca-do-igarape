extends SceneTree
## Teste E13c: camuflagem bloqueia inimigos comuns + tela de escolha de fase.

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
	print("=== Teste E13c: camuflagem e escolha de fase ===")

	var auto = load("res://tests/_auto.gd")
	var prog = auto.instalar_e_liberar_tudo(self)

	var raiz = load("res://scenes/root.tscn").instantiate()
	raiz.set_process_mode(Node.PROCESS_MODE_ALWAYS)
	root.add_child(raiz)
	for _i in 10:
		await process_frame

	var ger = raiz.get_node("Gerenciador")
	var jogo = raiz.get_node("Jogo")
	var pl = jogo.get_node("Player")
	var vit = pl.get_node("Vitals")
	var camu = pl.get_node("Camuflagem")
	ger.ir_para("gameplay")
	await process_frame

	# ---------------- CAMUFLAGEM ----------------
	print("\n --- camuflagem: inimigos comuns não atacam ---")
	var percep = load("res://scripts/game/percepcao.gd")
	_checar(percep != null, "módulo de percepção carrega")
	_checar(percep.pode_ver(pl), "sem camuflagem, Luma é visível")

	camu.ativar()
	await physics_frame
	_checar(camu.camuflada, "camuflagem ativa")
	_checar(not percep.pode_ver(pl), "camuflada, NÃO é vista")
	_checar(percep.pode_mirar(pl), "chefe ainda consegue MIRAR (sente vibração)")

	# cardume: morde só se vê
	var card = CharacterBody2D.new()
	card.set_script(load("res://scripts/actors/cardume_piranhas.gd"))
	card.position = pl.global_position + Vector2(6, 0)
	jogo.add_child(card)
	await physics_frame
	await physics_frame
	var vida_antes = vit.vida
	vit.vida = vit.vida_maxima
	vit._invencivel = 0.0
	for _i in 40:
		await physics_frame
	_checar(vit.vida == vit.vida_maxima,
			"cardume NÃO morde camuflada (vida %d)" % vit.vida)
	_checar(card.estado != 1, "cardume não entra em perseguição")

	# ariranha: idem
	var ari = CharacterBody2D.new()
	ari.set_script(load("res://scripts/actors/ariranha.gd"))
	ari.position = pl.global_position + Vector2(8, 0)
	jogo.add_child(ari)
	vit.vida = vit.vida_maxima
	vit._invencivel = 0.0
	for _i in 40:
		await physics_frame
	_checar(vit.vida == vit.vida_maxima,
			"ariranha NÃO morde camuflada (vida %d)" % vit.vida)

	# e ao DESCAMUFLAR, volta a atacar (prova que o teste não é vazio)
	camu.desativar()
	await physics_frame
	_checar(percep.pode_ver(pl), "descamuflada volta a ser visível")
	vit.vida = vit.vida_maxima
	vit._invencivel = 0.0
	var tomou := false
	for _i in 60:
		await physics_frame
		if vit.vida < vit.vida_maxima:
			tomou = true
			break
	_checar(tomou, "descamuflada, o inimigo volta a acertar (vida %d)" % vit.vida)

	for n in [card, ari]:
		if is_instance_valid(n):
			n.queue_free()
	await physics_frame

	# ---------------- ESCOLHA DE FASE ----------------
	print("\n --- tela de escolha de fase ---")
	ger.ir_para("menu")
	await process_frame
	_checar(ger.TOTAL_FASES == 3, "3 fases disponíveis")

	ger.abrir_fases()
	# A trava de transição conta SEGUNDOS. Em headless os frames passam em
	# milissegundos, então "esperar 20 frames" não vence 0,25 s: é preciso
	# esperar tempo de verdade.
	await create_timer(0.45).timeout
	_checar(ger.tela_atual == "fases", "tela de fases abre (%s)" % ger.tela_atual)
	_checar(ger.fase_escolhida == 0, "começa na fase 1")

	# navegação
	Input.action_press("move_down")
	await process_frame; await process_frame
	Input.action_release("move_down")
	await process_frame
	_checar(ger.fase_escolhida == 1, "descer seleciona a fase 2 (%d)" % (ger.fase_escolhida + 1))

	await process_frame
	Input.action_press("move_down")
	await process_frame; await process_frame
	Input.action_release("move_down")
	await process_frame
	_checar(ger.fase_escolhida == 2, "descer de novo seleciona a fase 3")
	await process_frame
	Input.action_press("move_down")
	await process_frame; await process_frame
	Input.action_release("move_down")
	await process_frame
	_checar(ger.fase_escolhida == 0, "volta ao topo (circular)")

	# entrar na fase 3
	ger.fase_escolhida = 2
	ger._entrar_na_fase(3)
	for _i in 10:
		await process_frame
	_checar(prog.fase_atual == 3, "entrou na fase 3")
	_checar(ger.tela_atual == "gameplay", "está jogando (%s)" % ger.tela_atual)
	_checar(prog.tem("esquiva"), "esquiva liberada ao entrar na fase 3")
	var f3 = jogo.get_node_or_null("Fases/Fase3")
	_checar(f3 != null and f3.visible, "Fase3 montada e visível")

	# voltar para a fase 1
	ger.abrir_fases()
	await process_frame
	ger._entrar_na_fase(1)
	for _i in 10:
		await process_frame
	_checar(prog.fase_atual == 1, "voltou para a fase 1")
	var f1 = jogo.get_node_or_null("Fases/Fase1")
	_checar(f1 != null and f1.visible, "Fase1 montada e visível")
	_checar(not jogo.get_node("Fases/Fase3").visible, "Fase3 desligada")

	_finalizar()


func _finalizar() -> void:
	print("")
	print("=== RESULTADO: %d ok, %d falhas ===" % [ok, falhas.size()])
	if falhas.is_empty():
		quit(0)
	else:
		for f in falhas:
			print("  - ", f)
		quit(1)
