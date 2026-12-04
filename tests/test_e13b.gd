extends SceneTree
## Teste E13 fases 2 e 3: esquiva, Sucuri como portão, lago do Colosso.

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
	print("=== Teste E13: fases 2 e 3 ===")

	var auto = load("res://tests/_auto.gd")
	var prog = auto.instalar(self)

	var raiz = load("res://scenes/root.tscn").instantiate()
	raiz.set_process_mode(Node.PROCESS_MODE_ALWAYS)
	root.add_child(raiz)
	for _i in 10:
		await process_frame

	var ger = raiz.get_node("Gerenciador")
	var jogo = raiz.get_node("Jogo")
	var pl = jogo.get_node("Player")
	var vit = pl.get_node("Vitals")
	var mundo = jogo.get_node("Mundo")
	var fases = jogo.get_node("Fases")

	ger.ir_para("gameplay")
	await process_frame

	# ---------- fase 2 ----------
	print("\n --- ida para a fase 2 ---")
	prog.ir_para_fase(2)
	for _i in 8:
		await process_frame

	var f2 = fases.get_node_or_null("Fase2")
	_checar(f2 != null, "Fase2 existe")
	_checar(f2.visible, "Fase2 está visível")
	_checar(not fases.get_node("Fase1").visible, "Fase1 desligada")
	_checar(prog.fase_atual == 2, "progressão está na fase 2")

	# o mapa da fase 2 tem galhos (T) — o cenário pedido
	var mapa2: PackedStringArray = mundo.mapa_de(2)
	var tem_galho := false
	for linha in mapa2:
		if "T" in linha:
			tem_galho = true
	_checar(tem_galho, "fase 2 tem galhos/galhos de árvore no cenário")

	# ---------- a pedra da mãe exige faro ----------
	print("\n --- pedra da mãe (esquiva) ---")
	var marcas = get_nodes_in_group("marca")
	var pedra: Node2D = null
	for m in marcas:
		if m.get("habilidade") == "esquiva":
			pedra = m
	_checar(pedra != null, "existe a marca da esquiva")
	if pedra:
		_checar(pedra.get("tipo_visual") == "pedra", "a marca é a pedra da mãe")
		_checar(not pedra.revelada, "começa escondida (só o Faro revela)")

		pl.global_position = pedra.global_position + Vector2(8, 0)
		await process_frame
		Input.action_press("interact")
		await process_frame; await process_frame
		Input.action_release("interact")
		_checar(ger.tela_atual == "gameplay", "sem faro não abre nada")

		pedra.definir_revelado(true)
		await process_frame; await physics_frame
		Input.action_press("interact")
		await process_frame; await process_frame
		Input.action_release("interact")
		await process_frame
		_checar(ger.tela_atual == "aprendizado", "com faro abre a cena (%s)" % ger.tela_atual)
		_checar(ger.habilidade_aprendida == "esquiva", "a cena é da esquiva")

		ger.concluir_aprendizado()
		await process_frame
		_checar(prog.tem("esquiva"), "esquiva desbloqueada")

	# ---------- a esquiva agora funciona ----------
	print("\n --- esquiva liberada ---")
	var cb = pl.get_node("Combate")
	pl.trava_input = 0.0
	vit.folego = vit.folego_maximo
	var negada = [false]
	cb.esquiva_bloqueada.connect(func(): negada[0] = true)
	Input.action_press("dodge_roll")
	await physics_frame; await physics_frame
	Input.action_release("dodge_roll")
	_checar(not negada[0], "esquiva NÃO é mais negada")
	_checar(cb.acao != 0, "Luma entra em estado de esquiva (acao=%d)" % cb.acao)

	# ---------- a Sucuri é o portão ----------
	print("\n --- Sucuri como portão ---")
	var suc = jogo.get_node_or_null("Sucuri")
	_checar(suc != null, "Sucuri existe")
	if suc:
		_checar(suc.visible, "derrotar/desbloquear ativa a Sucuri")

	# ---------- fase 3: o lago ----------
	print("\n --- fase 3: o lago do Colosso ---")
	prog.ir_para_fase(3)
	for _i in 10:
		await process_frame
	var f3 = fases.get_node_or_null("Fase3")
	_checar(f3 != null and f3.visible, "Fase3 ativa")
	_checar(not fases.get_node("Fase2").visible, "Fase2 desligada")

	var mapa3: PackedStringArray = mundo.mapa_de(3)
	var profundas := 0
	var raizes := 0
	for linha in mapa3:
		profundas += linha.count("#")
		raizes += linha.count("R")
	_checar(profundas >= 8, "o lago tem água profunda (%d tiles)" % profundas)
	_checar(raizes >= 6, "o lago tem raízes como passagem (%d)" % raizes)

	# água profunda é 2 no meio
	var achou_prof := false
	for y in mapa3.size():
		for x in mapa3[y].length():
			if mapa3[y][x] == "#":
				var pos := Vector2(x * 32 + 16, y * 32 + 16)
				if mundo.meio_em(pos) == 2:
					achou_prof = true
	_checar(achou_prof, "água profunda reconhecida como meio 2")

	# ---------- o Colosso acorda no lago ----------
	print("\n --- Colosso no lago ---")
	var col = jogo.get_node_or_null("Colosso")
	_checar(col != null, "Colosso existe")
	if col:
		_checar(col.visible, "Colosso visível na fase 3")
		_checar(col.fase == 0, "começa na fase 1 dele")
		_checar(f3.raizes_inteiras() >= 6, "raízes registradas e quebráveis (%d)"
				% f3.raizes_inteiras())

		# ---------- raiz quebra no ataque de área ----------
		var antes = f3.raizes_inteiras()
		# coloca o Colosso perto de uma raiz
		var alvo_raiz: Vector2 = Vector2.ZERO
		for r in f3._raizes:
			if r["inteira"]:
				alvo_raiz = r["pos"]
				break
		col.global_position = alvo_raiz + Vector2(20, 0)
		# Luma longe, para a raiz poder quebrar
		pl.global_position = alvo_raiz + Vector2(200, 0)
		await physics_frame
		col.ataque_conectou.emit("investida")
		await process_frame
		var depois = f3.raizes_inteiras()
		_checar(depois < antes, "ataque de área QUEBRA raiz (%d -> %d)" % [antes, depois])

		# raiz com Luma em cima NÃO quebra (evitar morte sem defesa)
		var outra: Vector2 = Vector2.ZERO
		for r in f3._raizes:
			if r["inteira"]:
				outra = r["pos"]
				break
		if outra != Vector2.ZERO:
			col.global_position = outra + Vector2(16, 0)
			pl.global_position = outra
			await physics_frame
			var n_antes = f3.raizes_inteiras()
			col.ataque_conectou.emit("investida")
			await process_frame
			_checar(f3.raizes_inteiras() == n_antes,
					"raiz sob os pés de Luma NÃO quebra")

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
