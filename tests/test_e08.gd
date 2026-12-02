extends SceneTree
## Teste da E08: Sucuri Territorial (minichefe).
##
## Verifica os tempos EXATOS da seção 5.2 do TDE1:
##   telegrafia 1,5 s · janela de punição 2 s · bote retilíneo

var falhas: Array[String] = []
var ok: int = 0


func _checar(cond: bool, desc: String) -> void:
	if cond:
		ok += 1
		print("  OK    ", desc)
	else:
		falhas.append(desc)
		print("  FALHA ", desc)


func _contar_frames_ate(cond: Callable, limite: int = 600) -> int:
	var n := 0
	while n < limite:
		await physics_frame
		n += 1
		if cond.call():
			return n
	return -1


func _init() -> void:
	print("=== Teste E08: Sucuri Territorial ===")

	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var suc = main.get_node_or_null("Sucuri")
	_checar(suc != null, "Sucuri existe na cena")
	if suc == null:
		_finalizar(); return

	var pl = main.get_node("Player")
	var vit = pl.get_node("Vitals")

	# --- estado inicial ---
	_checar(suc.fase == 0, "começa em OBSERVAÇÃO")
	_checar(suc.vida == suc.vida_maxima, "vida cheia (%d)" % suc.vida)
	_checar(suc.vida_maxima >= 6, "vida de minichefe (%d)" % suc.vida_maxima)

	# --- ciclo completo: telegrafia -> bote -> recuperação ---
	pl.global_position = suc.global_position + Vector2(-60, 0)
	vit.vida = vit.vida_maxima
	await physics_frame

	var viu_telegrafia := [false]
	var viu_bote := [false]
	var viu_janela := [false]
	suc.telegrafia_iniciada.connect(func(_d): viu_telegrafia[0] = true)
	suc.bote_iniciado.connect(func(_d): viu_bote[0] = true)
	suc.janela_punicao_aberta.connect(func(): viu_janela[0] = true)

	var frames: int = await _contar_frames_ate(func(): return suc.fase == 1, 900)
	_checar(frames > 0, "entra em TELEGRAFIA (após %d frames)" % frames)
	_checar(viu_telegrafia[0], "sinal telegrafia_iniciada emitido")

	# --- a telegrafia tem de durar 1,5 s ---
	var f_tele := 0
	while suc.fase == 1 and f_tele < 300:
		await physics_frame
		f_tele += 1
	var segundos_tele: float = float(f_tele) / 60.0
	print("    telegrafia durou %.2f s (%d frames)" % [segundos_tele, f_tele])
	_checar(segundos_tele > 1.35 and segundos_tele < 1.70,
			"telegrafia dura ~1,5 s (%.2f s)" % segundos_tele)
	_checar(viu_bote[0], "sinal bote_iniciado emitido")

	# --- o bote vai na direção travada ---
	_checar(suc.fase == 2, "está no BOTE")
	var dir_bote: Vector2 = suc._direcao_bote
	_checar(dir_bote.length() > 0.9, "direção do bote normalizada (%.2f)" % dir_bote.length())
	# o jogador estava à esquerda (-60,0), então a direção deve apontar para lá
	_checar(dir_bote.x < -0.7, "bote travou na direção do jogador (x=%.2f)" % dir_bote.x)

	# --- a janela de punição dura 2 s ---
	frames = await _contar_frames_ate(func(): return suc.fase == 3, 400)
	_checar(frames > 0, "entra em RECUPERAÇÃO (janela de punição)")
	_checar(viu_janela[0], "sinal janela_punicao_aberta emitido")
	_checar(suc.janela_aberta, "janela_aberta = true")

	var f_janela := 0
	while suc.fase == 3 and f_janela < 400:
		await physics_frame
		f_janela += 1
	var segundos_janela: float = float(f_janela) / 60.0
	print("    janela de punição durou %.2f s (%d frames)" % [segundos_janela, f_janela])
	_checar(segundos_janela > 1.85 and segundos_janela < 2.20,
			"janela de punição dura ~2,0 s (%.2f s)" % segundos_janela)
	_checar(not suc.janela_aberta, "janela fecha ao voltar à observação")

	# --- dano dobrado na janela de punição ---
	# força a janela de novo
	suc._entrar_telegrafia()
	await _contar_frames_ate(func(): return suc.fase == 3, 400)
	_checar(suc.janela_aberta, "forçou a janela de punição")

	var v0 = suc.vida
	suc.receber_dano(1, Vector2.RIGHT)
	var dano_janela = v0 - suc.vida
	print("    dano na janela: %d" % dano_janela)
	_checar(dano_janela == 2, "dano DOBRA na janela de punição (%d)" % dano_janela)

	# --- dano fora da janela não dobra ---
	suc.fase = 0
	suc._tempo = 0.0
	suc.janela_aberta = false
	await physics_frame
	v0 = suc.vida
	suc.receber_dano(1, Vector2.RIGHT)
	var dano_fora = v0 - suc.vida
	print("    dano fora da janela: %d" % dano_fora)
	_checar(dano_fora == 1, "dano normal fora da janela (%d)" % dano_fora)

	# --- bote acerta o jogador parado ---
	suc.fase = 0
	suc._tempo = 0.0
	suc.vida = suc.vida_maxima
	suc.janela_aberta = false
	pl.global_position = suc.global_position + Vector2(-40, 0)
	vit.vida = vit.vida_maxima
	await physics_frame
	var vida_antes = vit.vida

	# dispara o ciclo e NÃO sai do caminho
	await _contar_frames_ate(func(): return suc.fase == 2, 900)
	# fica parada no caminho
	await _contar_frames_ate(func(): return vit.vida < vida_antes, 200)
	_checar(vit.vida < vida_antes,
			"bote acerta quem fica no caminho (vida %d -> %d)" % [vida_antes, vit.vida])

	# --- morte ---
	var morreu := [false]
	if is_instance_valid(suc):
		suc.morreu.connect(func(): morreu[0] = true)
		suc.vida = 1
		suc.janela_aberta = false
		suc.receber_dano(5, Vector2.RIGHT)
		_checar(morreu[0], "sinal morreu emitido")
		_checar(suc.fase == 4, "fase vira MORTO")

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
