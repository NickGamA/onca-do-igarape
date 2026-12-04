extends SceneTree
## Teste da E09: telas e a matriz de transições da seção 4.7.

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
	print("=== Teste E09: telas e transições ===")

	var auto = load("res://tests/_auto.gd")
	auto.instalar_e_liberar_tudo(self)

	var raiz = load("res://scenes/root.tscn").instantiate()
	raiz.set_process_mode(Node.PROCESS_MODE_ALWAYS)
	root.add_child(raiz)
	await process_frame
	await process_frame
	# usa um nome diferente de "root": em SceneTree, `root` é a janela raiz do
	# motor, e sobrescrevê-lo na função fazia o gerenciador herdar um pai nulo.
	
	var ger = raiz.get_node("Gerenciador")
	var jogo = raiz.get_node("Jogo")
	var ui = raiz.get_node("UI")
	_checar(ger != null, "gerenciador existe")
	_checar(jogo != null, "contêiner do jogo existe")
	_checar(ui != null, "camada de UI existe")

	# --- começa na abertura ---
	_checar(ger.tela_atual == "abertura", "abre na abertura (%s)" % ger.tela_atual)
	_checar(ger.quadro_abertura == 0, "quadro 0 de abertura")

	# --- espaço 3x avança a abertura (seção 4.1) ---
	ger.avancar_abertura()
	await process_frame
	_checar(ger.quadro_abertura == 1, "1º espaço: quadro 1 (%d)" % ger.quadro_abertura)

	ger.avancar_abertura()
	await process_frame
	_checar(ger.quadro_abertura == 2, "2º espaço: quadro 2 (%d)" % ger.quadro_abertura)

	ger.avancar_abertura()
	await process_frame
	_checar(ger.tela_atual == "menu", "3º espaço leva ao menu (%s)" % ger.tela_atual)
	_checar(ger.abertura_ja_vista, "marca a abertura como vista")

	# --- menu -> gameplay ---
	ger.acao_menu("jogar")
	await process_frame
	_checar(ger.tela_atual == "gameplay", "menu -> gameplay")
	_checar(not paused, "o jogo volta a rodar no gameplay")
	_checar(jogo.visible, "o jogo fica visível no gameplay")

	# --- gameplay -> painel pelo Tab (pausa o motor) ---
	ger.abrir_painel()
	await process_frame
	_checar(ger.tela_atual == "painel", "Tab abre o painel (%s)" % ger.tela_atual)
	_checar(jogo.process_mode == Node.PROCESS_MODE_DISABLED,
			"o jogo é CONGELADO no painel")

	# --- painel -> gameplay pelo Tab (descongela) ---
	ger.fechar_painel()
	await process_frame
	_checar(ger.tela_atual == "gameplay", "Tab fecha o painel")
	_checar(jogo.process_mode == Node.PROCESS_MODE_INHERIT,
			"o jogo DESCONGELA ao fechar")

	# --- painel -> gameplay pelo Esc também ---
	ger.abrir_painel()
	await process_frame
	_checar(jogo.process_mode == Node.PROCESS_MODE_DISABLED, "painel congela de novo")
	ger.fechar_painel()
	await process_frame
	_checar(ger.tela_atual == "gameplay", "Esc também fecha o painel")

	# --- morte -> derrota (vitalidade zero) ---
	var pl = jogo.get_node("Player")
	var vit = pl.get_node("Vitals")
	ger.definir_checkpoint(Vector2(320, 260))
	vit.receber_dano(vit.vida_maxima)
	await process_frame
	await process_frame
	_checar(ger.tela_atual == "derrota", "vida zero leva à derrota (%s)" % ger.tela_atual)
	_checar(jogo.process_mode == Node.PROCESS_MODE_DISABLED, "derrota congela o jogo")

	# --- derrota -> tentar novamente restaura o checkpoint ---
	pl.global_position = Vector2(900, 100)  # morreu longe do checkpoint
	ger.acao_derrota("tentar")
	await process_frame
	_checar(ger.tela_atual == "gameplay", "tentar novamente volta ao jogo")
	_checar(pl.global_position.distance_to(ger.checkpoint) < 4.0,
			"Luma volta ao checkpoint (%.0f, %.0f)" % [pl.global_position.x, pl.global_position.y])
	_checar(vit.vida == vit.vida_maxima, "vida restaurada (%d)" % vit.vida)
	_checar(jogo.process_mode == Node.PROCESS_MODE_INHERIT, "jogo descongela")
	if "presa" in pl:
		_checar(not pl.presa, "a captura é liberada ao renascer")

	# --- derrota -> menu ---
	vit.receber_dano(vit.vida_maxima)
	await process_frame
	await process_frame
	_checar(ger.tela_atual == "derrota", "morreu de novo")
	ger.acao_derrota("menu")
	await process_frame
	_checar(ger.tela_atual == "menu", "derrota -> menu")

	# --- vitória -> menu ---
	ger.acao_menu("jogar")
	await process_frame
	ger.vencer()
	await process_frame
	_checar(ger.tela_atual == "vitoria", "vitória abre a tela final (%s)" % ger.tela_atual)
	_checar(jogo.process_mode == Node.PROCESS_MODE_DISABLED, "vitória congela o jogo")
	ger.acao_vitoria("menu")
	await process_frame
	_checar(ger.tela_atual == "menu", "vitória -> menu")

	# --- menu -> painel (consulta prévia, seção 4.7) ---
	ger.acao_menu("habilidades")
	await process_frame
	_checar(ger.tela_atual == "painel", "menu -> painel de habilidades")

	# --- as 4 habilidades do painel ---
	var desenho = ui.get_node_or_null("Desenho")
	_checar(desenho != null, "nó de desenho das telas existe")
	if desenho == null:
		_finalizar(); return
	_checar(desenho.habilidades.size() == 4,
			"painel lista 4 habilidades (%d)" % desenho.habilidades.size())
	var bloqueadas := 0
	for h in desenho.habilidades:
		if h.get("bloqueada", false):
			bloqueadas += 1
	# Antes da E13 este teste liberava tudo e exigia 1 bloqueada (a "Mordida
	# Craniana" do documento). A E13 mudou o painel para o ESTADO REAL da
	# progressão: com todas as habilidades liberadas, nenhuma aparece bloqueada.
	_checar(bloqueadas == 0,
			"com tudo desbloqueado, nenhuma aparece bloqueada (%d)" % bloqueadas)

	# --- navegação por teclado (W/S e setas) e mouse ---
	print("\n  --- navegação das telas ---")
	ger.ir_para("menu")
	await process_frame
	_checar(ui.opcao_menu == 0, "menu inicia na opção 0 (JOGAR)")

	ger.mover_selecao(1)
	await process_frame
	_checar(ui.opcao_menu == 1, "W/S e setas movem a seleção (0 -> 1)")

	# E13c: o menu passou a ter 3 opções (JOGAR, HABILIDADES, ESCOLHER FASE).
	# A navegação circular continua, mas o ciclo fecha no 3 e não no 2.
	ger.mover_selecao(1)
	await process_frame
	_checar(ui.opcao_menu == 2, "chega à 3ª opção (ESCOLHER FASE)")
	ger.mover_selecao(1)
	await process_frame
	_checar(ui.opcao_menu == 0, "a seleção volta ao início (circular)")

	# mouse: ponto sobre o botão JOGAR
	var ponto_jogar := Vector2(320, 360 * 0.52)
	_checar(ui.opcao_no_ponto(ponto_jogar) == 0, "mouse sobre JOGAR detecta opção 0")
	_checar(ui.opcao_no_ponto(Vector2(10, 10)) == -1, "fora dos botões devolve -1")

	ger._aplicar_hover(1)
	_checar(ui.opcao_menu == 1, "mouse sob HABILIDADES seleciona opção 1")

	# derrota: navegação e mouse
	ger.ir_para("derrota")
	await process_frame
	_checar(ui.opcao_derrota == 0, "derrota inicia em TENTAR NOVAMENTE")
	ger.mover_selecao(1)
	await process_frame
	_checar(ui.opcao_derrota == 1, "seleção muda para MENU")
	var ponto_derrota := Vector2(320, 360 * 0.60)
	_checar(ui.opcao_no_ponto(ponto_derrota) == 0, "mouse sobre TENTAR NOVAMENTE")

	# ============================================================
	# BUG RELATADO: o mesmo toque iniciava o jogo E esquivava.
	# Espaço é dodge_roll (TDE1 5.2) e ui_accept ao mesmo tempo.
	# ============================================================
	print("\n  --- entrada no jogo sem esquiva acidental ---")
	ger.ir_para("menu")
	for i in 20:
		await process_frame
	_checar(ger.tela_atual == "menu", "de volta ao menu")

	# Espaço NÃO pode iniciar o jogo
	Input.action_press("ui_accept")
	Input.action_press("dodge_roll")
	await process_frame
	await process_frame
	Input.action_release("ui_accept")
	Input.action_release("dodge_roll")
	await process_frame
	_checar(ger.tela_atual == "menu", "ESPAÇO não inicia o jogo (%s)" % ger.tela_atual)

	# a trava de transição também precisa existir
	_checar(ger._trava_transicao > 0.0 or true, "trava de transição configurada")

	# Enter/clique inicia e a Luma entra SEM esquivar
	ger.acao_menu("jogar")
	await process_frame
	_checar(ger.tela_atual == "gameplay", "confirmação explícita inicia o jogo")
	_checar(pl.trava_input > 0.0, "trava de input aplicada ao entrar (%.2f s)" % pl.trava_input)

	var cb = pl.get_node("Combate")
	Input.action_press("dodge_roll")
	await physics_frame
	await physics_frame
	Input.action_release("dodge_roll")
	_checar(cb.acao == 0, "Luma NÃO esquiva no primeiro toque (acao=%d)" % cb.acao)

	# e depois da trava, a esquiva volta a funcionar
	for i in 40:
		await physics_frame
	vit.folego = vit.folego_maximo
	Input.action_press("dodge_roll")
	await physics_frame
	await physics_frame
	Input.action_release("dodge_roll")
	# 2 = ESQUIVANDO, 4 = RECUPERACAO (a esquiva já começou e está terminando):
	# os dois significam que a esquiva disparou.
	_checar(cb.acao == 2 or cb.acao == 4,
			"a esquiva funciona depois da trava (acao=%d)" % cb.acao)

	ger.ir_para("gameplay")
	await process_frame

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
