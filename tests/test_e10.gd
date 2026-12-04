extends SceneTree
## Teste da E10: Colosso do Remanso, chefe final em 3 fases.

var falhas: Array[String] = []
var ok: int = 0


func _checar(cond: bool, desc: String) -> void:
	if cond:
		ok += 1
		print("  OK    ", desc)
	else:
		falhas.append(desc)
		print("  FALHA ", desc)


func _contar_ate(cond: Callable, limite: int = 900) -> int:
	var n := 0
	while n < limite:
		await physics_frame
		n += 1
		if cond.call():
			return n
	return -1


## A fase 1 deixa os chefes desligados (eles são das fases 2 e 3). Este
## teste mede o chefe, então liga o nó antes de tudo.
func _ativar_chefe(arvore, nome: String) -> Node:
	var no = arvore.root.find_child(nome, true, false)
	if no:
		no.visible = true
		no.process_mode = Node.PROCESS_MODE_INHERIT
	return no


func _init() -> void:
	print("=== Teste E10: Colosso do Remanso ===")

	var auto = load("res://tests/_auto.gd")
	auto.instalar_e_liberar_tudo(self)

	var raiz = load("res://scenes/root.tscn").instantiate()
	raiz.set_process_mode(Node.PROCESS_MODE_ALWAYS)
	root.add_child(raiz)
	await process_frame
	await process_frame

	var jogo = raiz.get_node("Jogo")
	var ger = raiz.get_node("Gerenciador")
	var pl = jogo.get_node("Player")
	var vit = pl.get_node("Vitals")
	_ativar_chefe(self, "Colosso")
	var col = jogo.get_node_or_null("Colosso")

	_checar(col != null, "Colosso existe na cena")
	if col == null:
		_finalizar(); return

	ger.ir_para("gameplay")
	await process_frame

	# --- estado inicial ---
	_checar(col.fase == 0, "começa na FASE 1")
	_checar(col.vida == col.vida_maxima, "vida cheia (%d)" % col.vida)
	_checar(col.vida_maxima >= 30, "vida de chefe final (%d)" % col.vida_maxima)
	_checar(not col.janela_aberta, "começa blindado (sem janela)")

	# --- regra de dano: fora da janela é bloqueado ---
	var v0 = col.vida
	col.receber_dano(1, Vector2.LEFT)
	_checar(col.vida == v0, "golpe fora da janela é BLOQUEADO (%d de dano)" % (v0 - col.vida))
	_checar(col._bloqueou > 0.0, "aviso de bloqueio disparado")

	# --- dano na janela ---
	col.janela_aberta = true
	v0 = col.vida
	col.receber_dano(1, Vector2.LEFT)
	var dano = v0 - col.vida
	print("    dano na janela: %d" % dano)
	_checar(dano == 3, "dano x3 na janela (%d)" % dano)

	# --- fase 2 ao cair abaixo de 66% ---
	col.vida = int(col.vida_maxima * 0.60)
	col.janela_aberta = true
	col.receber_dano(1, Vector2.LEFT)
	await physics_frame
	_checar(col.fase == 1, "cai para a FASE 2 abaixo de 66%% (fase=%d)" % col.fase)

	# --- fase 3 ao cair abaixo de 33% ---
	col.vida = int(col.vida_maxima * 0.30)
	col.janela_aberta = true
	col.receber_dano(1, Vector2.LEFT)
	await physics_frame
	_checar(col.fase == 2, "cai para a FASE 3 abaixo de 33%% (fase=%d)" % col.fase)

	# --- na fase 3 os tempos encurtam ---
	_checar(col._tempo_telegrafia() < 1.3,
			"telegrafia encurta na fúria (%.2f s)" % col._tempo_telegrafia())
	_checar(col._tempo_recuperacao() < 2.2,
			"recuperação encurta na fúria (%.2f s)" % col._tempo_recuperacao())

	# --- ele não fica parado: anda na observação ---
	col.vida = col.vida_maxima
	col.fase = 0
	col.estado = 0
	col._tempo = 0.0
	pl.global_position = col.global_position + Vector2(-300, 0)
	await physics_frame
	var pos0 = col.global_position
	for i in 40:
		await physics_frame
	_checar(col.global_position.distance_to(pos0) > 8.0,
			"o Colosso se move na observação (%.1f px)" % col.global_position.distance_to(pos0))

	# --- ataques disponíveis por fase ---
	var vistos := {}
	col._semente = 777
	col.vida = col.vida_maxima
	col.fase = 0
	for i in 12:
		col._escolher_ataque(200.0)
		vistos[col.ataque_atual] = true
	_checar(vistos.has("investida"), "fase 1 usa investida")
	_checar(vistos.has("mordida"), "fase 1 usa mordida")
	_checar(not vistos.has("varredura"), "fase 1 NÃO usa varredura")

	vistos.clear()
	col.fase = 1
	for i in 20:
		col._escolher_ataque(200.0)
		vistos[col.ataque_atual] = true
	_checar(vistos.has("varredura"), "fase 2 usa varredura de cauda")
	_checar(vistos.has("submersao"), "fase 2 usa submersão")

	# --- submersão desloca o corpo ---
	col.fase = 1
	col.global_position = Vector2(500, 250)
	col.ataque_atual = "submersao"
	pl.global_position = Vector2(700, 250)
	col._iniciar_execucao()
	_checar(col.estado == 4, "submersão entra no estado SUBMERSO")
	var pos_antes = col.global_position
	for i in 60:
		await physics_frame
	_checar(col.global_position.distance_to(pos_antes) > 20.0,
			"ele emerge em outro ponto (%.0f px)" % col.global_position.distance_to(pos_antes))

	# --- o ataque acerta o jogador parado ---
	col.vida = col.vida_maxima
	col.fase = 0
	col.estado = 0
	col.janela_aberta = false
	col.ataque_atual = "mordida"
	col.global_position = pl.global_position + Vector2(-26, 0)
	col._direcao = Vector2.RIGHT
	vit.vida = vit.vida_maxima
	vit._invencivel = 0.0  # limpa i-frame de testes anteriores
	var vida_antes = vit.vida
	col._iniciar_execucao()
	for i in 60:
		await physics_frame
		if vit.vida < vida_antes:
			break
	_checar(vit.vida < vida_antes,
			"mordida acerta quem fica no caminho (vida %d -> %d)" % [vida_antes, vit.vida])

	# --- morte leva à vitória (seção 4.7) ---
	ger.ir_para("gameplay")
	await process_frame
	col.morreu.connect(func(): ger.vencer())
	col.vida = 1
	col.janela_aberta = true
	col.receber_dano(5, Vector2.LEFT)
	await process_frame
	await process_frame
	_checar(col.fase == 3, "fase vira MORTO (%d)" % col.fase)
	_checar(ger.tela_atual == "vitoria",
			"derrotar o Colosso leva à VITÓRIA (%s)" % ger.tela_atual)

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
