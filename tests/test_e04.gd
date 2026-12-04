extends SceneTree
## Teste da E04: Rastro Sensorial e sentinela.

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
	print("=== Teste E04: Rastro Sensorial ===")

	var auto = load("res://tests/_auto.gd")
	auto.instalar_e_liberar_tudo(self)

	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var pl = main.get_node_or_null("Player")
	_checar(pl != null, "Player existe")

	var rs = pl.get_node_or_null("RastroSensorial")
	_checar(rs != null, "nó RastroSensorial existe no Player")
	if rs == null:
		_finalizar(); return

	var rastros: Array = get_nodes_in_group("rastro")
	# E13: a marca de desbloqueio também entra no grupo 'rastro', porque é o
	# Faro que revela a passagem secreta. O grupo cresceu de propósito — o
	# teste passa a exigir os 4 rastros do cenário MAIS a marca.
	_checar(rastros.size() >= 4, "rastros no grupo 'rastro' (obtido %d)" % rastros.size())
	_checar(get_nodes_in_group("marca").size() >= 1,
			"existe marca de desbloqueio revelável pelo Faro")

	# todos começam invisíveis
	var invisiveis := 0
	for r in rastros:
		if r.modulate.a < 0.05:
			invisiveis += 1
	_checar(invisiveis == rastros.size(), "todos começam invisíveis (%d/%d)" % [invisiveis, rastros.size()])

	# com Luma andando, não ativa
	Input.action_press("move_right")
	for i in 20:
		await physics_frame
	_checar(not rs.ativo, "não ativa enquanto anda")
	Input.action_release("move_right")

	# parada por menos de 2s: ainda não ativa
	for i in 40:  # ~0.66s a 60fps
		await physics_frame
	_checar(not rs.ativo, "não ativa antes de 2 s parada (progresso %.2f)" % rs.progresso())

	# espera o tempo completo
	for i in 130:
		await physics_frame
	_checar(rs.ativo, "ativa após 2 s parada")
	_checar(rs.progresso() >= 1.0, "progresso chega a 1.0")

	# rastros próximos ficam visíveis
	await process_frame
	var perto = main.get_node("Rastros/Rastro1")
	_checar(perto.revelado, "rastro próximo foi revelado")
	_checar(perto.modulate.a > 0.5, "alpha do rastro subiu (%.2f)" % perto.modulate.a)

	# rastro fora do raio não aparece
	var longe = main.get_node_or_null("Rastros/RastroLonge")
	if longe == null:
		# cria um bem longe para o teste
		longe = load("res://scenes/props/rastro.tscn").instantiate()
		longe.position = Vector2(1500, 1500)
		main.add_child(longe)
		await process_frame
	_checar(not longe.revelado, "rastro fora do raio continua invisível")

	# voltar a andar desativa
	Input.action_press("move_left")
	for i in 30:
		await physics_frame
	Input.action_release("move_left")
	_checar(not rs.ativo, "desativa ao voltar a andar")
	await process_frame
	_checar(not perto.revelado, "rastro volta a esconder")

	# --- sentinela ---
	var sent = main.get_node_or_null("Sentinela")
	_checar(sent != null, "Sentinela existe")
	if sent:
		_checar(sent.estado == 0, "começa patrulhando")
		_checar(sent.alcance_visao > 0.0, "tem alcance de visão (%.0f)" % sent.alcance_visao)

		var x0 = sent.global_position.x
		for i in 40:
			await physics_frame
		_checar(absf(sent.global_position.x - x0) > 3.0, "sentinela se move na patrulha (%.1f px)" % absf(sent.global_position.x - x0))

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
