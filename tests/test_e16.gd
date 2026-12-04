extends SceneTree
## Teste E16: cena de vitória com créditos ao derrotar o Colosso.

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
	print("=== Teste E16: vitória e créditos ===")

	var auto = load("res://tests/_auto.gd")
	var prog = auto.instalar_e_liberar_tudo(self)

	var raiz = load("res://scenes/root.tscn").instantiate()
	raiz.set_process_mode(Node.PROCESS_MODE_ALWAYS)
	root.add_child(raiz)
	await create_timer(0.35).timeout

	var ger = raiz.get_node("Gerenciador")
	var jogo = raiz.get_node("Jogo")
	var cred = raiz.get_node("Creditos")
	var tela = raiz.get_node("Creditos/Tela")

	# ---------- entrar na fase 3 ----------
	ger.ir_para("gameplay")
	await create_timer(0.25).timeout
	ger._entrar_na_fase(3)
	await create_timer(0.3).timeout
	raiz.get_node("IntroFase/Tela").fechar()
	await create_timer(0.6).timeout
	_checar(ger.tela_atual == "gameplay", "jogando a fase 3")

	var col = jogo.get_node("Colosso")
	_checar(col != null, "Colosso existe")

	# ---------- matar o Colosso dispara a vitória ----------
	print("\n --- derrotar o Colosso abre os créditos ---")
	_checar(not cred.visible, "créditos escondidos enquanto se joga")

	col.vida = 1
	col.janela_aberta = true
	col.receber_dano(5, Vector2.LEFT)
	await create_timer(0.2).timeout
	_checar(col.fase == 3, "o Colosso morreu no jogo")

	# a cena espera o corpo sumir (2,2 s), então damos tempo
	await create_timer(2.8).timeout
	_checar(ger.tela_atual == "vitoria",
			"derrotá-lo leva à tela de vitória (%s)" % ger.tela_atual)
	_checar(cred.visible, "a cena de créditos está visível")
	_checar(prog.fases_concluidas.has(3), "a fase 3 fica marcada como concluída")

	# ---------- a imagem e o letreiro ----------
	print("\n --- imagem e letreiro ---")
	_checar(tela.imagem != null, "a imagem da vitória foi carregada")
	# a cena já rola há alguns segundos (esperamos o corpo do chefe sumir),
	# então o que importa é que esteja no COMEÇO e não no fim
	_checar(tela._rolagem < tela._altura_total() * 0.5,
			"o letreiro está no começo (%.0f de %.0f px)" % [tela._rolagem, tela._altura_total()])
	_checar(tela.LINHAS.size() > 10, "o letreiro tem %d linhas" % tela.LINHAS.size())

	var textos: Array[String] = []
	for l in tela.LINHAS:
		textos.append(l["s"])
	var junto := " | ".join(textos)
	_checar("LUMA VENCEU" in junto, "a mensagem diz que Luma venceu")
	_checar("Nícolas Gama Giglioli" in junto, "crédito: Nícolas Gama Giglioli")
	_checar("Rafael Lima Neves" in junto, "crédito: Rafael Lima Neves")
	_checar("Júlio César" in junto, "crédito do professor: Júlio César")
	_checar("Colosso" in junto, "conta que o Colosso deixou o lago")

	# ---------- o letreiro rola ----------
	print("\n --- o letreiro sobe ---")
	var antes: float = tela._rolagem
	for _i in 40:
		await process_frame
	_checar(tela._rolagem > antes, "o letreiro se move (%.1f px)" % tela._rolagem)
	_checar(not tela._acabou, "ainda não terminou")

	# acelerar com Enter
	var v0: float = tela._rolagem
	Input.action_press("interact")
	for _i in 30:
		await process_frame
	Input.action_release("interact")
	_checar(tela._rolagem - v0 > 10.0, "Enter acelera o letreiro (%.1f px)" % (tela._rolagem - v0))

	# ---------- terminar e ir ao menu ----------
	print("\n --- fim do letreiro pede o menu ---")
	tela._rolagem = tela._altura_total() - 1.0
	for _i in 20:
		await process_frame
	_checar(tela._acabou, "o letreiro termina")
	_checar(cred.visible, "a cena continua visível até o jogador confirmar")

	# o Control pede o menu
	var pediu := [false]
	tela.pediu_menu.connect(func(): pediu[0] = true)
	tela._pediu = false
	Input.action_press("interact")
	for _i in 5:
		await process_frame
	Input.action_release("interact")
	await create_timer(0.2).timeout
	_checar(pediu[0], "a cena pede para voltar ao menu")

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
