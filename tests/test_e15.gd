extends SceneTree
## Teste E15: Sucuri na fase 2 + abertura de fase com imagem e legenda.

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
	print("=== Teste E15: Sucuri na fase 2 e aberturas ===")

	var auto = load("res://tests/_auto.gd")
	var prog = auto.instalar_e_liberar_tudo(self)

	var raiz = load("res://scenes/root.tscn").instantiate()
	raiz.set_process_mode(Node.PROCESS_MODE_ALWAYS)
	root.add_child(raiz)
	await create_timer(0.35).timeout

	var ger = raiz.get_node("Gerenciador")
	var jogo = raiz.get_node("Jogo")
	var pl = jogo.get_node("Player")
	var intro = raiz.get_node("IntroFase")
	var intro_ctl = raiz.get_node("IntroFase/Tela")

	# ---------- SUCURI NA FASE 2 ----------
	print("\n --- Sucuri aparece na fase 2 ---")
	ger.ir_para("gameplay")
	await create_timer(0.25).timeout

	# entra direto na fase 2, SEM passar pelo desbloqueio da pedra.
	# Era exatamente o caminho que deixava a Sucuri invisível.
	ger._entrar_na_fase(2)
	await create_timer(0.3).timeout
	_checar(ger.tela_atual == "abertura_fase", "fase 2 começa pela abertura (%s)" % ger.tela_atual)
	ger.concluir_abertura_fase()
	await create_timer(0.45).timeout
	_checar(prog.fase_atual == 2, "está na fase 2")
	_checar(ger.tela_atual == "gameplay", "jogando (%s)" % ger.tela_atual)

	var suc = jogo.get_node_or_null("Sucuri")
	_checar(suc != null, "o nó da Sucuri existe")
	if suc:
		_checar(suc.visible, "a Sucuri ESTÁ VISÍVEL na fase 2 (era o bug)")
		_checar(suc.process_mode == Node.PROCESS_MODE_INHERIT, "a Sucuri está processando")
		_checar(suc.vivo, "começa viva")
		var f2 = jogo.get_node("Fases/Fase2")
		_checar(f2.visible, "a Fase2 está ativa")

	# ela tem de estar dentro do mapa
	var mundo = jogo.get_node("Mundo")
	var mapa = mundo.mapa_de(2)
	var dentro: bool = (suc.global_position.x >= 0.0
			and suc.global_position.x <= mapa[0].length() * 32.0
			and suc.global_position.y >= 0.0
			and suc.global_position.y <= mapa.size() * 32.0)
	_checar(dentro, "a Sucuri está dentro dos limites do mapa (%.0f, %.0f)"
			% [suc.global_position.x, suc.global_position.y])

	# e é possível atacá-la
	var vida_antes: int = suc.vida
	suc.janela_aberta = true
	suc.receber_dano(1, Vector2.RIGHT)
	_checar(suc.vida < vida_antes, "dá para ferir a Sucuri (%d -> %d)" % [vida_antes, suc.vida])

	# ---------- ABERTURA DA FASE 1 ----------
	print("\n --- abertura da fase 1 com imagem ---")
	var ab = load("res://scripts/game/aberturas.gd")
	_checar(ab.tem_imagem(1), "a fase 1 tem imagem de abertura")
	_checar(ab.tem_imagem(2), "a fase 2 tem imagem de abertura")
	_checar(not ab.tem_imagem(3), "a fase 3 ainda não tem imagem (usa só texto)")

	var d1 = ab.de(1)
	_checar(d1["titulo"] != "", "fase 1 tem título")
	_checar(d1["legenda"].length() > 60, "fase 1 tem legenda (%d chars)" % d1["legenda"].length())
	var d2 = ab.de(2)
	_checar(d2["legenda"].length() > 60, "fase 2 tem legenda (%d chars)" % d2["legenda"].length())
	_checar(d1["legenda"] != d2["legenda"], "as legendas são diferentes")

	# ---------- a tela aparece ao escolher a fase ----------
	ger.abrir_fases()
	await create_timer(0.4).timeout
	ger._entrar_na_fase(1)
	await create_timer(0.3).timeout

	_checar(ger.tela_atual == "abertura_fase", "entrar na fase 1 abre a abertura")
	_checar(intro.visible, "o nó da abertura está visível")
	_checar(intro_ctl.imagem != null, "a IMAGEM foi carregada")
	_checar(intro_ctl.titulo == d1["titulo"], "o título foi passado (%s)" % intro_ctl.titulo)
	_checar(intro_ctl.legenda == d1["legenda"], "a legenda foi passada")
	_checar(ger.tela_atual != "gameplay", "NÃO entrou no jogo ainda")
	_checar(jogo.process_mode == Node.PROCESS_MODE_DISABLED, "o jogo está congelado atrás")

	# ---------- confirmar entra no jogo ----------
	print("\n --- confirmar a abertura ---")
	intro_ctl.fechar()
	await create_timer(0.4).timeout
	_checar(ger.tela_atual == "gameplay", "confirmar entra no jogo (%s)" % ger.tela_atual)
	_checar(not intro.visible, "a abertura some")
	_checar(prog.fase_atual == 1, "está na fase 1")

	# ---------- a abertura da fase 3 funciona sem imagem ----------
	print("\n --- fase 3 (sem imagem) não quebra ---")
	ger.abrir_fases()
	await create_timer(0.4).timeout
	ger._entrar_na_fase(3)
	await create_timer(0.3).timeout
	_checar(ger.tela_atual == "abertura_fase", "fase 3 também tem abertura")
	_checar(intro_ctl.imagem == null, "sem imagem, desenha só o texto")
	intro_ctl.fechar()
	await create_timer(0.6).timeout
	_checar(ger.tela_atual == "gameplay", "fase 3 entra normalmente (%s)" % ger.tela_atual)
	await create_timer(0.3).timeout
	var col = jogo.get_node_or_null("Colosso")
	_checar(col != null and col.visible, "o Colosso aparece na fase 3")
	if suc and is_instance_valid(suc):
		_checar(not suc.visible, "a Sucuri fica desligada na fase 3")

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
