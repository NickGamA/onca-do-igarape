extends SceneTree
## Teste E13 fase 1: progressão, bloqueio de água e desbloqueio do nado.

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
	print("=== Teste E13: fase 1, progressao e desbloqueio do nado ===")

	# autoload nao existe em teste -s: instala e usa por NO, nao pelo
	# identificador global (que nem compila antes do no existir).
	var auto = load("res://tests/_auto.gd")
	var prog = auto.instalar(self)

	var raiz = load("res://scenes/root.tscn").instantiate()
	root.add_child(raiz)
	await process_frame
	await process_frame

	var ger = raiz.get_node("Gerenciador")
	var jogo = raiz.get_node("Jogo")
	var pl = jogo.get_node("Player")
	var vit = pl.get_node("Vitals")
	var mundo = jogo.get_node("Mundo")
	var fase1 = jogo.get_node("Fases/Fase1") if jogo.has_node("Fases/Fase1") else raiz.get_node_or_null("Jogo/Fases/Fase1")

	ger.ir_para("gameplay")
	await process_frame

	# ---------- progressão inicial ----------
	print("\n --- estado inicial da progressao ---")
	_checar(prog.fase_atual == 1, "começa na fase 1")
	_checar(prog.tem("faro"), "Faro já está desbloqueado (é um sentido)")
	_checar(not prog.tem("nado"), "Nado BLOQUEADO no início")
	_checar(not prog.tem("esquiva"), "Esquiva BLOQUEADA no início")

	var painel = prog.para_painel()
	_checar(painel.size() == 4, "painel mostra 4 habilidades")
	var nado_painel = painel[2]
	_checar(nado_painel["bloqueada"], "painel marca Nado como bloqueada")
	_checar("Nado" in str(nado_painel["nome"]), "painel tem a entrada de Nado")

	# ---------- a água barra sem nado ----------
	print("\n --- agua barra a passagem sem a habilidade ---")
	_checar(mundo.meio_em(Vector2(13 * 32, 12 * 32)) == 2,
			"o mapa tem água profunda no meio (meio=%d)" % mundo.meio_em(Vector2(13 * 32, 12 * 32)))

	# coloca Luma na margem e tenta entrar na água funda
	pl.global_position = Vector2(9 * 32, 12 * 32)
	await physics_frame
	var antes = pl.global_position
	var aviso_recebido = [false]
	var nat = pl.get_node("Natacao")
	nat.agua_bloqueada.connect(func(): aviso_recebido[0] = true)

	# anda para a direita em direção à água funda por 2 s
	for i in 120:
		Input.action_press("move_right")
		await physics_frame
	Input.action_release("move_right")
	await physics_frame

	var entrou = mundo.meio_em(pl.global_position) != 0
	_checar(not entrou, "NÃO entra na água sem nado (meio=%d)" % mundo.meio_em(pl.global_position))
	_checar(aviso_recebido[0], "emite aviso agua_bloqueada")

	# ---------- esquiva bloqueada ----------
	print("\n --- esquiva bloqueada na fase 1 ---")
	var cb = pl.get_node("Combate")
	var negada = [false]
	cb.esquiva_bloqueada.connect(func(): negada[0] = true)
	pl.trava_input = 0.0
	vit.folego = vit.folego_maximo
	Input.action_press("dodge_roll")
	await physics_frame
	await physics_frame
	Input.action_release("dodge_roll")
	_checar(negada[0], "esquiva é NEGADA e avisa")
	_checar(cb.acao == 0, "Luma não entra em estado de esquiva (acao=%d)" % cb.acao)

	# ---------- a marca exige o faro ----------
	print("\n --- marca de desbloqueio exige o Faro ---")
	var marcas = jogo.get_tree().get_nodes_in_group("marca")
	_checar(marcas.size() > 0, "existe marca na fase 1 (%d)" % marcas.size())
	var marca = marcas[0]
	_checar(marca.get("habilidade") == "nado", "a marca concede o nado")
	_checar(not marca.revelada, "marca começa NÃO revelada (invisível sem faro)")

	# teleporta para perto da marca e tenta interagir sem faro
	pl.global_position = marca.global_position + Vector2(10, 0)
	await process_frame
	await physics_frame
	Input.action_press("interact")
	await process_frame
	await process_frame
	Input.action_release("interact")
	_checar(ger.tela_atual == "gameplay", "sem faro, interagir NÃO abre a tela")
	_checar(not marca.usada, "marca continua não usada")

	# ---------- com o faro, a marca aparece e a tela abre ----------
	print("\n --- com o Faro a passagem secreta aparece ---")
	marca.definir_revelado(true)
	await process_frame
	await physics_frame
	_checar(marca.revelada, "faro revela a marca")

	print("    debug: marca.usada=", marca.usada, " revelada=", marca.revelada,
			" dist=", pl.global_position.distance_to(marca.global_position),
			" raio=", marca.get("raio"))
	Input.action_press("interact")
	await process_frame
	await process_frame
	Input.action_release("interact")
	await process_frame
	print("    debug pos-interact: usada=", marca.usada, " tela=", ger.tela_atual)
	_checar(ger.tela_atual == "aprendizado",
			"interagir revelada abre a TELA DE APRENDIZADO (%s)" % ger.tela_atual)
	_checar(ger.habilidade_aprendida == "nado", "a tela sabe que é o nado")

	# ---------- concluir desbloqueia ----------
	print("\n --- concluir a cena desbloqueia a habilidade ---")
	ger.concluir_aprendizado()
	await process_frame
	_checar(prog.tem("nado"), "Nado agora está desbloqueado")
	_checar(ger.tela_atual == "gameplay", "volta ao gameplay (%s)" % ger.tela_atual)
	_checar(not prog.tem("esquiva"), "Esquiva CONTINUA bloqueada (é da fase 2)")
	var painel2 = prog.para_painel()
	_checar(not painel2[2]["bloqueada"], "painel mostra Nado desbloqueado")

	# ---------- agora a água aceita ----------
	print("\n --- agora a agua aceita a entrada ---")
	pl.global_position = Vector2(9 * 32, 12 * 32)
	await physics_frame
	nat._ultima_segura = Vector2.ZERO
	for i in 150:
		Input.action_press("move_right")
		await physics_frame
	Input.action_release("move_right")
	await physics_frame
	var meio_final = mundo.meio_em(pl.global_position)
	_checar(meio_final != 0, "COM nado, entra na água (meio=%d)" % meio_final)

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
