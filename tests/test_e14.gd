extends SceneTree
## Teste E14: tela de pausa com menu (continuar, habilidades, fases, menu).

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
	print("=== Teste E14: pausa ===")

	var auto = load("res://tests/_auto.gd")
	var prog = auto.instalar_e_liberar_tudo(self)

	var raiz = load("res://scenes/root.tscn").instantiate()
	raiz.set_process_mode(Node.PROCESS_MODE_ALWAYS)
	root.add_child(raiz)
	await create_timer(0.3).timeout

	var ger = raiz.get_node("Gerenciador")
	var jogo = raiz.get_node("Jogo")
	var pl = jogo.get_node("Player")
	var vit = pl.get_node("Vitals")
	var desenho = ger._camada_ui.get_node("Desenho")

	ger.ir_para("gameplay")
	await create_timer(0.3).timeout
	_checar(ger.tela_atual == "gameplay", "começa jogando")

	# ---------- abrir a pausa ----------
	print("\n --- abrir a pausa ---")
	ger.abrir_pausa()
	await create_timer(0.3).timeout
	_checar(ger.tela_atual == "painel", "Tab abre a pausa (%s)" % ger.tela_atual)
	_checar(ger.mostrar_habilidades == false, "abre no MENU, não nas habilidades")
	_checar(ger.opcao_pausa == 0, "primeira opção destacada: CONTINUAR")
	_checar(desenho.mostrar_habilidades == false, "a TELA mostra o menu de pausa")
	_checar(jogo.process_mode == Node.PROCESS_MODE_DISABLED, "o jogo está congelado")

	# ---------- navegar ----------
	print("\n --- navegar pelas opções ---")
	Input.action_press("move_down")
	await create_timer(0.12).timeout
	Input.action_release("move_down")
	await create_timer(0.12).timeout
	_checar(ger.opcao_pausa == 1, "desce para HABILIDADES")
	_checar(desenho.opcao_pausa == 1, "o destaque aparece na tela")

	Input.action_press("move_down")
	await create_timer(0.12).timeout
	Input.action_release("move_down")
	await create_timer(0.12).timeout
	_checar(ger.opcao_pausa == 2, "desce para ESCOLHER FASE")

	Input.action_press("move_down")
	await create_timer(0.12).timeout
	Input.action_release("move_down")
	await create_timer(0.12).timeout
	_checar(ger.opcao_pausa == 3, "desce para MENU PRINCIPAL")

	Input.action_press("move_down")
	await create_timer(0.12).timeout
	Input.action_release("move_down")
	await create_timer(0.12).timeout
	_checar(ger.opcao_pausa == 0, "volta ao topo (circular)")

	# ---------- habilidades como sub-tela ----------
	print("\n --- habilidades dentro da pausa ---")
	ger.acao_pausa("habilidades")
	await create_timer(0.2).timeout
	_checar(ger.tela_atual == "painel", "continua na tela de pausa")
	_checar(ger.mostrar_habilidades, "mostra o painel de habilidades")
	_checar(desenho.mostrar_habilidades, "a TELA mostra as habilidades")
	_checar(desenho.habilidades.size() == 4, "lista as 4 habilidades")

	ger.mostrar_habilidades = false
	await create_timer(0.2).timeout
	_checar(ger.tela_atual == "painel", "volta ao menu de pausa")

	# ---------- continuar ----------
	print("\n --- continuar ---")
	ger.acao_pausa("continuar")
	await create_timer(0.3).timeout
	_checar(ger.tela_atual == "gameplay", "CONTINUAR volta ao jogo")
	_checar(jogo.process_mode == Node.PROCESS_MODE_INHERIT, "o jogo descongela")

	# ---------- sair para o menu ----------
	print("\n --- sair para o menu principal ---")
	ger.abrir_pausa()
	await create_timer(0.3).timeout
	# estraga o estado de propósito, para provar que o menu limpa
	vit.vida = 1
	vit.folego = 2.0
	pl.global_position = Vector2(500, 400)
	ger.opcao_pausa = 3
	ger.acao_pausa("menu")
	await create_timer(0.4).timeout
	# solta qualquer tecla de navegação ainda pressionada: ela continua válida
	# fora da tela e faria Luma andar/nadar antes da medição do fôlego.
	for a in ["move_down", "move_up", "move_left", "move_right"]:
		Input.action_release(a)
	await create_timer(0.1).timeout

	_checar(ger.tela_atual == "menu", "sai para o menu principal (%s)" % ger.tela_atual)
	_checar(vit.vida == vit.vida_maxima, "vida restaurada ao sair (vida %d)" % vit.vida)
	print("    debug folego=", vit.folego, " max=", vit.folego_maximo,
			" tela=", ger.tela_atual, " pos=", pl.global_position)
	_checar(vit.folego == vit.folego_maximo, "fôlego restaurado ao sair")
	_checar(ger.opcao_pausa == 0, "a pausa reabre em CONTINUAR")
	_checar(prog.tem("nado"), "a PROGRESSÃO é preservada (nado continua)")

	# ---------- e voltar a jogar recomeça a fase ----------
	print("\n --- voltar a jogar recomeça a fase ---")
	ger.acao_menu("jogar")
	await create_timer(0.3).timeout
	_checar(ger.tela_atual == "gameplay", "JOGAR volta ao jogo")
	_checar(vit.vida == vit.vida_maxima, "entra com vida cheia")
	var longe: bool = pl.global_position.distance_to(Vector2(500, 400)) > 50.0
	_checar(longe, "Luma recomeça na posição da fase, não onde morreu")

	# ---------- Esc também fecha ----------
	print("\n --- ESC continua fechando ---")
	ger.abrir_pausa()
	await create_timer(0.3).timeout
	Input.action_press("ui_cancel")
	await create_timer(0.12).timeout
	Input.action_release("ui_cancel")
	await create_timer(0.2).timeout
	_checar(ger.tela_atual == "gameplay", "ESC sai da pausa (%s)" % ger.tela_atual)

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
