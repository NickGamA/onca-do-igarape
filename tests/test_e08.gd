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


## A fase 1 deixa os chefes desligados (eles são das fases 2 e 3). Este
## teste mede o chefe, então liga o nó antes de tudo.
func _ativar_chefe(arvore, nome: String) -> Node:
	var no = arvore.root.find_child(nome, true, false)
	if no:
		no.visible = true
		no.process_mode = Node.PROCESS_MODE_INHERIT
	return no


func _init() -> void:
	print("=== Teste E08: Sucuri Territorial ===")

	var auto = load("res://tests/_auto.gd")
	auto.instalar_e_liberar_tudo(self)

	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	_ativar_chefe(self, "Sucuri")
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
	# Longe o suficiente para não disparar o ataque rápido (que é de 52 px).
	pl.global_position = suc.global_position + Vector2(-110, 0)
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
	print("    dano na janela: %d (multiplicador x%d)" % [dano_janela, suc.multiplicador_punicao])
	_checar(dano_janela == suc.multiplicador_punicao,
			"dano multiplicado na janela de punição (%d = x%d)" % [dano_janela, suc.multiplicador_punicao])

	# --- dano fora da janela é BLOQUEADO (regra da E08c) ---
	suc.fase = 0
	suc._tempo = 0.0
	suc.janela_aberta = false
	await physics_frame
	v0 = suc.vida
	suc.receber_dano(1, Vector2.RIGHT)
	var dano_fora = v0 - suc.vida
	print("    dano fora da janela: %d (esperado 0)" % dano_fora)
	_checar(dano_fora == 0, "golpe fora da janela é BLOQUEADO (%d de dano)" % dano_fora)
	_checar(suc._bloqueou > 0.0, "aviso visual de bloqueio disparado")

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

	# ============================================================
	# E08b — o que a Helen pediu: luta mais difícil e ataque de captura
	# ============================================================
	print("\n  --- E08b: vida maior e ataque de captura ---")

	# Reusa a MESMA instância: criar uma segunda deixava duas Sucuris na cena
	# e o teste acabava falando com a que já tinha sido liberada.
	var suc2 = suc

	_checar(suc2.vida_maxima >= 15, "vida do chefe aumentou (%d)" % suc2.vida_maxima)
	_checar(suc2.multiplicador_punicao >= 3,
			"punição recompensa mais (x%d)" % suc2.multiplicador_punicao)

	# enroscada indisponível com vida cheia
	suc2.vida = suc2.vida_maxima
	suc2.fase = 0
	_checar(not suc2.enroscada_disponivel(),
			"enroscada NÃO disponível com vida cheia (%d%%)" % int(suc2.fracao_vida() * 100))

	# disponível abaixo de 40%
	suc2.vida = int(suc2.vida_maxima * 0.35)
	_checar(suc2.enroscada_disponivel(),
			"enroscada disponível a 35%% da vida")

	# acima de 40% continua indisponível
	suc2.vida = int(suc2.vida_maxima * 0.45)
	_checar(not suc2.enroscada_disponivel(), "acima de 40%% ainda não aparece")

	suc2.vida = int(suc2.vida_maxima * 0.35)

	# --- a captura acontece e trava o jogador ---
	suc2.global_position = pl.global_position + Vector2(40, 0)
	suc2.fase = 0
	suc2._tempo = 0.0
	suc2.ataque = 1  # força a enroscada
	vit.vida = vit.vida_maxima
	vit.folego = vit.folego_maximo
	pl.presa = false
	await physics_frame

	var capturou := [false]
	suc2.capturou_jogador.connect(func(): capturou[0] = true)
	suc2._iniciar_captura()
	await physics_frame
	_checar(suc2.capturando, "capturando = true")
	_checar(capturou[0], "sinal capturou_jogador emitido")
	_checar(pl.presa, "o Player é marcado como presa")
	_checar(suc2.tentativas_restantes == 3,
			"3 tentativas de escape (%d)" % suc2.tentativas_restantes)

	# presa: não anda
	var pos_antes = pl.global_position
	Input.action_press("move_right")
	for i in 20:
		await physics_frame
	Input.action_release("move_right")
	_checar(pl.global_position.distance_to(pos_antes) < 2.0,
			"presa, Luma não se move (%.1f px)" % pl.global_position.distance_to(pos_antes))

	# a Sucuri não pode ser atacada enquanto prende
	var vida_suc_antes = suc2.vida
	suc2.receber_dano(5, Vector2.RIGHT)
	_checar(suc2.vida == vida_suc_antes, "presa, a Sucuri não toma dano")

	# --- tentativas de escape custam fôlego ---
	var folego_antes = vit.folego
	var ok1 = suc2.tentar_escapar()
	_checar(ok1, "primeira tentativa de escape aceita")
	_checar(vit.folego < folego_antes,
			"escape custa fôlego (%.0f -> %.0f)" % [folego_antes, vit.folego])
	_checar(suc2.tentativas_restantes == 2, "restam 2 tentativas")

	suc2.tentar_escapar()
	_checar(suc2.capturando, "ainda presa com 1 tentativa restante")

	var escapou := [false]
	suc2.jogador_escapou.connect(func(): escapou[0] = true)
	suc2.tentar_escapar()
	await physics_frame
	_checar(not suc2.capturando, "escapou na 3ª tentativa")
	_checar(escapou[0], "sinal jogador_escapou emitido")
	_checar(not pl.presa, "o Player volta a se mover")

	# --- sem fôlego, a tentativa não conta e o aperto machuca ---
	suc2._iniciar_captura()
	await physics_frame
	vit.folego = 5.0
	var vida_antes_aperto = vit.vida
	var ok_sem_folego = suc2.tentar_escapar()
	await physics_frame
	_checar(not ok_sem_folego, "sem fôlego a tentativa falha")
	_checar(vit.vida < vida_antes_aperto,
			"sem fôlego o aperto machuca (vida %d -> %d)" % [vida_antes_aperto, vit.vida])
	_checar(suc2.tentativas_restantes == 3,
			"tentativa falha não gasta tentativa (%d)" % suc2.tentativas_restantes)

	# --- o aperto causa dano ao longo do tempo ---
	# Precisar reabrir: a captura anterior já tinha sido solta acima.
	if not is_instance_valid(suc2):
		print("    AVISO: a Sucuri foi liberada antes do teste do aperto")
		_finalizar(); return
	suc2.vida = suc2.vida_maxima
	if not suc2.capturando:
		suc2._iniciar_captura()
		await physics_frame
	vit.vida = 3
	vit.vida_maxima = 3
	vit.folego = 100.0
	var vida_ini = vit.vida
	# Limpa a pausa do gastar_folego anterior e dá tempo de a Sucuri processar.
	suc2._tempo_aperto = 0.0
	for i in 130:  # ~2,2 s presa (o aperto vem a cada 1,6 s)
		await physics_frame
	_checar(vit.vida < vida_ini,
			"o aperto tira vida com o tempo (vida %d -> %d)" % [vida_ini, vit.vida])

	if is_instance_valid(suc2) and suc2.capturando:
		suc2._soltar()
	await physics_frame

	# ============================================================
	# E08c: ataque rápido de aproximação e velocidade
	# ============================================================
	print("\n  --- E08c: ataque rápido e velocidade ---")
	if not is_instance_valid(suc2):
		_finalizar(); return
	suc2.vida = suc2.vida_maxima
	suc2.fase = 0
	suc2._tempo = 0.0
	suc2.janela_aberta = false
	_checar(suc2.VEL_OBSERVACAO >= 80.0,
			"ela se move rápido na observação (%.0f)" % suc2.VEL_OBSERVACAO)

	# colar no jogador dispara o ataque rápido
	pl.global_position = suc2.global_position + Vector2(30, 0)
	vit.vida = vit.vida_maxima
	vit.folego = 100.0
	await physics_frame
	await physics_frame
	_checar(suc2.ataque == 2 or suc2.fase == 1,
			"colar nela dispara o ATAQUE RÁPIDO (ataque=%d fase=%d)" % [suc2.ataque, suc2.fase])
	_checar(suc2._tempo_telegrafia <= 0.4,
			"telegrafia do rápido é curta (%.2f s)" % suc2._tempo_telegrafia)

	# e ela acerta quem fica colado
	var vida_colado = vit.vida
	for i in 60:
		await physics_frame
		if vit.vida < vida_colado:
			break
	_checar(vit.vida < vida_colado,
			"o ataque rápido acerta quem está colado (vida %d -> %d)" % [vida_colado, vit.vida])

	# --- morte (por último: ela libera o nó, então nada pode usá-lo depois) ---
	var morreu := [false]
	if is_instance_valid(suc2):
		suc2.morreu.connect(func(): morreu[0] = true)
		suc2.vida = 1
		# golpe só entra na janela de punição — regra da E08c
		suc2.janela_aberta = true
		suc2.receber_dano(5, Vector2.RIGHT)
		_checar(morreu[0], "sinal morreu emitido")
		_checar(suc2.fase == 5, "fase vira MORTO (%d)" % suc2.fase)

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
