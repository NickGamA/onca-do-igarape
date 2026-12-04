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
	await _entrar_na_fase(ger, 3)
	_checar(prog.fase_atual == 3, "entrou na fase 3")
	_checar(ger.tela_atual == "gameplay", "está jogando (%s)" % ger.tela_atual)
	_checar(prog.tem("esquiva"), "esquiva liberada ao entrar na fase 3")
	var f3 = jogo.get_node_or_null("Fases/Fase3")
	_checar(f3 != null and f3.visible, "Fase3 montada e visível")

	# voltar para a fase 1
	ger.abrir_fases()
	await create_timer(0.4).timeout
	await _entrar_na_fase(ger, 1)
	_checar(prog.fase_atual == 1, "voltou para a fase 1")
	var f1 = jogo.get_node_or_null("Fases/Fase1")
	_checar(f1 != null and f1.visible, "Fase1 montada e visível")
	_checar(not jogo.get_node("Fases/Fase3").visible, "Fase3 desligada")

	# ---------------- RELATO DA HELEN ----------------
	print("\n --- nao conseguia selecionar a fase ---")

	# 1. o MENU tem 3 opcoes e a terceira e alcancavel
	ger.ir_para("menu")
	await create_timer(0.4).timeout
	_checar(ger._camada_ui != null, "camada de UI disponivel")
	ger._camada_ui.opcao_menu = 0
	ger.mover_selecao(1)
	_checar(ger._camada_ui.opcao_menu == 1, "menu: desce para HABILIDADES")
	ger.mover_selecao(1)
	_checar(ger._camada_ui.opcao_menu == 2, "menu: desce para ESCOLHER FASE (3a opcao)")
	ger.mover_selecao(1)
	_checar(ger._camada_ui.opcao_menu == 0, "menu: volta ao topo (circular)")

	# 2. escolher a fase pelo menu abre a tela
	ger.acao_menu("fases")
	await create_timer(0.4).timeout
	_checar(ger.tela_atual == "fases", "menu leva a tela de fases")

	# 3. o CLIQUE na tela de fases funciona (era o que nao abria)
	var cartao2 := Vector2(640.0 * 0.5, 74.0 + 66.0)   # centro do cartao do meio
	var indice_clique: int = ger._camada_ui.opcao_no_ponto(cartao2)
	_checar(indice_clique == 2, "clique no cartao do meio aponta a fase 2 (obtido %d)" % indice_clique)

	# 4. confirmar pela funcao que o clique usa
	ger._confirmar(2)
	await create_timer(0.3).timeout
	var t2 = root.find_child("Tela", true, false)
	if t2 and t2.has_method("fechar"):
		t2.fechar()
	await create_timer(0.5).timeout
	_checar(prog.fase_atual == 2, "confirmar o cartao 2 entra na fase 2")

	# 5. ENTER tambem escolhe
	ger.acao_menu("fases")
	await create_timer(0.4).timeout
	ger.fase_escolhida = 2
	ger._confirmar_fase_escolhida()
	await create_timer(0.3).timeout
	var intro3 = root.find_child("Tela", true, false)
	if intro3 and intro3.has_method("fechar"):
		intro3.fechar()
	await create_timer(0.5).timeout
	_checar(prog.fase_atual == 3, "ENTER no cartao 3 entra na fase 3")

	# ---------------- BORDAS DO MAPA ----------------
	print("\n --- Luma nao pode sair da tela ---")
	await _entrar_na_fase(ger, 1)
	var mundo = jogo.get_node("Mundo")
	var mapa = mundo.mapa_de(1)
	var largura_px: float = mapa[0].length() * 32.0
	var altura_px: float = mapa.size() * 32.0
	_checar(mundo.has_method("limitar"), "o mundo sabe limitar a posicao")

	# canto superior esquerdo, andando para fora
	pl.global_position = Vector2(60, 60)
	await physics_frame
	for _i in 90:
		Input.action_press("move_left")
		Input.action_press("move_up")
		await physics_frame
	Input.action_release("move_left")
	Input.action_release("move_up")
	await physics_frame
	_checar(pl.global_position.x >= 0.0 and pl.global_position.y >= 0.0,
			"nao sai pelo canto superior esquerdo (%.0f, %.0f)" % [pl.global_position.x, pl.global_position.y])

	# canto inferior direito
	pl.global_position = Vector2(largura_px - 60, altura_px - 60)
	await physics_frame
	for _i in 90:
		Input.action_press("move_right")
		Input.action_press("move_down")
		await physics_frame
	Input.action_release("move_right")
	Input.action_release("move_down")
	await physics_frame
	_checar(pl.global_position.x <= largura_px and pl.global_position.y <= altura_px,
			"nao sai pelo canto inferior direito (%.0f <= %.0f, %.0f <= %.0f)" % [
				pl.global_position.x, largura_px, pl.global_position.y, altura_px])

	# a esquiva tambem nao pode furar a borda (o Combate move o corpo)
	pl.global_position = Vector2(40, altura_px * 0.5)
	await physics_frame
	prog.desbloquear("esquiva")
	pl.trava_input = 0.0
	pl.get_node("Vitals").folego = 100.0
	for _i in 20:
		Input.action_press("move_left")
		await physics_frame
	Input.action_release("move_left")
	Input.action_press("dodge_roll")
	await physics_frame; await physics_frame
	Input.action_release("dodge_roll")
	for _i in 25:
		await physics_frame
	_checar(pl.global_position.x >= 0.0,
			"esquiva nao atravessa a borda esquerda (x=%.0f)" % pl.global_position.x)

	# ---------------- O BUG RELATADO PELA HELEN ----------------
	# "joga direto para a primeira fase sem opção de escolha das outras duas"
	print("\n --- o destaque PRECISA aparecer na tela ---")
	ger.ir_para("menu")
	await create_timer(0.4).timeout
	ger.abrir_fases()
	await create_timer(0.4).timeout

	var desenho = ger._camada_ui.get_node_or_null("Desenho")
	_checar(desenho != null, "camada de desenho existe")
	_checar(desenho.fase_escolhida == 0, "tela começa destacando a fase 1")

	# ↓ uma vez: o DESTAQUE NA TELA tem de mudar, não só a variável
	Input.action_press("move_down")
	await create_timer(0.12).timeout
	Input.action_release("move_down")
	await create_timer(0.12).timeout
	_checar(ger.fase_escolhida == 1, "gerenciador: seleção foi para a fase 2")
	_checar(desenho.fase_escolhida == 1,
			"A TELA mostra o destaque na fase 2 (era o bug: ficava em 0 = %d)"
			% desenho.fase_escolhida)

	# ↓ de novo
	Input.action_press("move_down")
	await create_timer(0.12).timeout
	Input.action_release("move_down")
	await create_timer(0.12).timeout
	_checar(desenho.fase_escolhida == 2, "a tela acompanha até a fase 3")

	# e ENTER entra na fase que está DESTACADA (a 3), não na 1
	ger._confirmar_fase_escolhida()
	await create_timer(0.3).timeout
	if intro3 and intro3.has_method("fechar"):
		intro3.fechar()
	await create_timer(0.5).timeout
	_checar(prog.fase_atual == 3,
			"ENTER entra na fase DESTACADA (fase %d), não na primeira" % prog.fase_atual)
	_checar(jogo.get_node("Fases/Fase3").visible, "Fase3 é a que está rodando")

	# a Luma não pode ter andado enquanto a tela estava aberta
	ger.abrir_fases()
	await create_timer(0.4).timeout
	var pos_antes = pl.global_position
	for _i in 30:
		Input.action_press("move_down")
		await process_frame
	Input.action_release("move_down")
	await create_timer(0.2).timeout
	_checar(pl.global_position.distance_to(pos_antes) < 4.0,
			"navegar a lista NÃO move a Luma (%.1f px)" %
			pl.global_position.distance_to(pos_antes))

	_finalizar()


## Entra numa fase atravessando a abertura da E15.
##
## A partir da E15 entrar numa fase abre uma tela de imagem+legenda, e o jogo
## só começa quando ela fecha. Os testes anteriores a isso chamavam
## _entrar_na_fase() e esperavam estar jogando — o que deixou de ser verdade.
func _entrar_na_fase(ger, numero: int) -> void:
	ger._entrar_na_fase(numero)
	await create_timer(0.3).timeout
	var t = root.find_child("Tela", true, false)
	if t and t.has_method("fechar"):
		t.fechar()
	await create_timer(0.5).timeout


func _finalizar() -> void:
	print("")
	print("=== RESULTADO: %d ok, %d falhas ===" % [ok, falhas.size()])
	if falhas.is_empty():
		quit(0)
	else:
		for f in falhas:
			print("  - ", f)
		quit(1)
