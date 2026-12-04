extends CharacterBody2D
## Colosso do Remanso — chefe final (E10)
##
## É o jacaré-açu anômalo da seção 2 do TDE1: escala colossal, focinho
## exagerado, cristas pós-orbitais acentuadas. Três fases, e cada uma muda o
## REPERTÓRIO, não só os números — é isso que faz um chefe ser três lutas.
##
##   FASE 1 (100-66%)  MORDIDA e INVESTIDA
##                     Ensina o básico: telegraphia, esquiva, punição.
##
##   FASE 2 (66-33%)   + VARREDURA DE CAUDA e SUBMERSÃO
##                     A varredura vem em arco e não dá para esquivar para o
##                     lado: tem de sair para trás. A submersão o tira do campo
##                     e ele volta por baixo — quem ficar parado é atingido.
##
##   FASE 3 (33-0%)    + FÚRIA
##                     Os tempos encurtam 25%, a investida quebra o cenário e
##                     ele encadeia dois ataques seguidos.
##
## Regra de dano herdada da Sucuri (E08c): ele só é ferível na janela de
## punição. Fora dela, escamas. É o que transforma a luta em leitura de padrão
## em vez de trocação.
##
## Checkpoint: ao entrar na fase 2 e na fase 3, o gerenciador de telas é
## avisado, para a derrota devolver o jogador ao ponto certo (seção 4.7).

signal vida_alterada(atual: int, maxima: int)
signal fase_alterada(numero: int)
signal telegrafia_iniciada(ataque: String, direcao: Vector2)
signal ataque_conectou(ataque: String)
signal janela_punicao_aberta
signal morreu

enum Fase { UM, DOIS, TRES, MORTO }
enum Estado { OBSERVANDO, TELEGRAFIANDO, EXECUTANDO, RECUPERANDO, SUBMERSO }

const T_TELEGRAFIA := 1.3
const T_TELEGRAFIA_FURIA := 0.95
const T_RECUPERACAO := 2.2
const T_RECUPERACAO_FURIA := 1.7
const T_OBSERVACAO := 1.4

const VEL_INVESTIDA := 430.0
const VEL_MORDIDA := 300.0
const ALCANCE_INVESTIDA := 260.0
const ALCANCE_MORDIDA := 58.0

@export var vida_maxima: int = 36
@export var dano := 1
@export var raio_ameaca: float = 210.0

var vida: int = 36
var fase: Fase = Fase.UM
var estado: Estado = Estado.OBSERVANDO
var ataque_atual: String = ""
var janela_aberta: bool = false
var vivo: bool = true

var _tempo: float = 0.0
var _tempo_janela: float = T_RECUPERACAO
var _direcao: Vector2 = Vector2.RIGHT
var _origem: Vector2 = Vector2.ZERO
var _jogador: Node2D
var _piscar: float = 0.0
var _bloqueou: float = 0.0
var _ja_acertou: bool = false
var _tempo_submerso: float = 0.0
var _submerso_alvo: Vector2 = Vector2.ZERO
var _encadeado: bool = false
var _semente: int = 424242
var _ciclos: int = 0
var _percepcao = load("res://scripts/game/percepcao.gd")
## Último ponto em que ele SENTIU Luma. Contra camuflagem ele golpeia aqui.
var _ultima_conhecida: Vector2 = Vector2.ZERO


func _ready() -> void:
	add_to_group("inimigo")
	add_to_group("chefe")
	vida = vida_maxima
	_jogador = _achar_jogador()
	fase_alterada.emit(1)


func _achar_jogador() -> Node2D:
	var atual: Node = self
	while atual != null:
		var p := atual.get_node_or_null("Player")
		if p is Node2D:
			return p
		atual = atual.get_parent()
	var lista := get_tree().get_nodes_in_group("player")
	if not lista.is_empty():
		return lista[0] as Node2D
	return null


func _physics_process(delta: float) -> void:
	if fase == Fase.MORTO:
		return
	if _jogador == null:
		_jogador = _achar_jogador()

	if _piscar > 0.0:
		_piscar = maxf(_piscar - delta, 0.0)
	if _bloqueou > 0.0:
		_bloqueou = maxf(_bloqueou - delta, 0.0)

	_tempo += delta

	match estado:
		Estado.OBSERVANDO:
			_estado_observando(delta)
		Estado.TELEGRAFIANDO:
			velocity = Vector2.ZERO
			if _tempo >= _tempo_telegrafia():
				_iniciar_execucao()
		Estado.EXECUTANDO:
			_estado_executando(delta)
		Estado.RECUPERANDO:
			velocity = velocity.move_toward(Vector2.ZERO, 900.0)
			if _tempo >= _tempo_recuperacao():
				_terminar_recuperacao()
		Estado.SUBMERSO:
			_estado_submerso(delta)

	move_and_slide()
	queue_redraw()


# ------------------------------------------------------------------ tempos

func _tempo_telegrafia() -> float:
	if fase == Fase.TRES:
		return T_TELEGRAFIA_FURIA
	return T_TELEGRAFIA


func _tempo_recuperacao() -> float:
	if fase == Fase.TRES:
		return T_RECUPERACAO_FURIA
	return T_RECUPERACAO


# ------------------------------------------------------------------ fases

func fracao_vida() -> float:
	return float(vida) / float(maxi(vida_maxima, 1))


func _fase_pela_vida() -> Fase:
	var f := fracao_vida()
	if f > 0.66:
		return Fase.UM
	if f > 0.33:
		return Fase.DOIS
	return Fase.TRES


func _verificar_fase() -> void:
	var nova := _fase_pela_vida()
	if nova == fase:
		return
	fase = nova
	fase_alterada.emit(int(fase) + 1)
	# interrompe o ciclo: a mudança de fase tem de ser sentida
	estado = Estado.OBSERVANDO
	_tempo = 0.0
	janela_aberta = false
	if _jogador and _jogador.has_node("Vitals"):
		pass


# ------------------------------------------------------------------ ataques

func _estado_observando(_delta: float) -> void:
	if _jogador == null:
		return
	_atualizar_memoria()
	# CAMUFLAGEM: ele não VÊ Luma escondida, mas sente a vibração da água e
	# golpeia o último lugar onde ela esteve. Isso torna a camuflagem útil
	# (o golpe cai atrás de quem se moveu) sem virar invencibilidade.
	var alvo_pos: Vector2 = _percepcao.posicao_mira(_jogador, _ultima_conhecida)
	var para := alvo_pos - global_position
	var dist := para.length()

	# Encara o jogador e se aproxima devagar. Nunca fica parado.
	_direcao = para.normalized()
	var passo := 22.0
	if dist > 120.0:
		passo = 58.0
	velocity = para.normalized() * passo

	if _tempo < T_OBSERVACAO:
		return
	if dist > raio_ameaca:
		return
	_escolher_ataque(dist)


## Guarda onde ela está quando ele consegue senti-la.
func _atualizar_memoria() -> void:
	if _jogador != null and not _percepcao.camuflada(_jogador):
		_ultima_conhecida = _jogador.global_position


func _escolher_ataque(dist: float) -> void:
	var opcoes: Array[String] = ["investida", "mordida"]
	if fase != Fase.UM:
		opcoes.append("varredura")
		opcoes.append("submersao")
	if dist < ALCANCE_MORDIDA + 20.0:
		# Reescolha de perto: sem ternário aqui de propósito. Atribuir uma
		# LISTA por ternário uma linha depois de um if foi o que travou a
		# compilação na máquina da Helen.
		opcoes = ["mordida"]
		if fase != Fase.UM:
			opcoes.append("varredura")

	_semente = (_semente * 1103515245 + 12345) & 0x7FFFFFFF
	ataque_atual = opcoes[_semente % opcoes.size()]
	estado = Estado.TELEGRAFIANDO
	_tempo = 0.0
	velocity = Vector2.ZERO
	if _jogador:
		var mira: Vector2 = _percepcao.posicao_mira(_jogador, _ultima_conhecida)
		_direcao = (mira - global_position).normalized()
	telegrafia_iniciada.emit(ataque_atual, _direcao)


func _iniciar_execucao() -> void:
	_tempo = 0.0
	_origem = global_position
	_ja_acertou = false
	estado = Estado.EXECUTANDO
	if ataque_atual == "submersao":
		estado = Estado.SUBMERSO
		_tempo_submerso = 0.0
		# reaparece perto do jogador, deslocado
		if _jogador:
			# Mesmo motivo: ternário dentro de argumento de função, e ainda
			# quebrado em duas linhas. Virou if explícito.
			var desvio := 40.0
			if _semente % 2 == 0:
				desvio = -40.0
			_submerso_alvo = _percepcao.posicao_mira(_jogador, _ultima_conhecida) \
					+ Vector2(desvio, 0)


func _estado_executando(delta: float) -> void:
	match ataque_atual:
		"investida":
			velocity = _direcao * VEL_INVESTIDA
			_checar_acerto(30.0)
			if global_position.distance_to(_origem) >= ALCANCE_INVESTIDA or _tempo >= 1.1:
				_abrir_janela()
		"mordida":
			velocity = _direcao * VEL_MORDIDA
			_checar_acerto(38.0)
			if global_position.distance_to(_origem) >= ALCANCE_MORDIDA or _tempo >= 0.42:
				_abrir_janela()
		"varredura":
			# Arco de 180 graus na frente: sair para o lado não basta.
			velocity = Vector2.ZERO
			_direcao = _direcao.rotated(delta * 2.2)
			_checar_acerto(88.0)
			if _tempo >= 0.85:
				_abrir_janela()
		_:
			_abrir_janela()


func _checar_acerto(raio: float) -> void:
	if _ja_acertou or _jogador == null:
		return
	# A distância é medida contra a posição de MIRA. Quem saiu do lugar com a
	# camuflagem ativa sai do golpe — que é a recompensa por ter se movido.
	var mira: Vector2 = _percepcao.posicao_mira(_jogador, _ultima_conhecida)
	if global_position.distance_to(mira) > raio:
		return
	if _percepcao.camuflada(_jogador) and \
			global_position.distance_to(_jogador.global_position) > raio:
		return
	_ja_acertou = true
	var vitais := _jogador.get_node_or_null("Vitals")
	if vitais and vitais.has_method("forcar_dano"):
		# forcar_dano: o ataque do chefe não é anulado pelo i-frame da esquiva
		# anterior. Sem isso, quem esquivava uma vez ficava imune à seguinte.
		vitais.forcar_dano(dano)
		vitais.ficar_invencivel(0.7)
		var longe := (_jogador.global_position - global_position).normalized()
		_jogador.global_position += longe * 22.0
	ataque_conectou.emit(ataque_atual)


func _estado_submerso(delta: float) -> void:
	velocity = Vector2.ZERO
	_atualizar_memoria()
	_tempo_submerso += delta
	# afunda por 0,7 s e emerge no alvo, causando dano em área
	if _tempo_submerso >= 0.7:
		global_position = _submerso_alvo
		_direcao = (Vector2.DOWN if _jogador == null else
				(_jogador.global_position - global_position).normalized())
		_checar_acerto(52.0)
		_abrir_janela()


func _abrir_janela() -> void:
	estado = Estado.RECUPERANDO
	_tempo = 0.0
	_tempo_janela = _tempo_recuperacao()
	velocity = Vector2.ZERO
	janela_aberta = true
	janela_punicao_aberta.emit()


func _terminar_recuperacao() -> void:
	janela_aberta = false
	_ciclos += 1
	# Na fase 3 ele encadeia: um ciclo sim, outro não.
	if fase == Fase.TRES and not _encadeado and _jogador:
		_encadeado = true
		estado = Estado.OBSERVANDO
		_tempo = T_OBSERVACAO  # pula a espera
		return
	_encadeado = false
	estado = Estado.OBSERVANDO
	_tempo = 0.0


# ------------------------------------------------------------------ dano

func receber_dano(quantidade: int, _direcao: Vector2 = Vector2.ZERO) -> void:
	if fase == Fase.MORTO:
		return
	# Só ferível na janela: fora dela, escamas.
	if not janela_aberta:
		_piscar = 0.10
		_bloqueou = 0.25
		return

	vida = maxi(vida - quantidade * 3, 0)
	_piscar = 0.18
	vida_alterada.emit(vida, vida_maxima)
	if vida <= 0:
		_morrer()
		return
	_verificar_fase()
	queue_redraw()


func _morrer() -> void:
	fase = Fase.MORTO
	vivo = false
	janela_aberta = false
	velocity = Vector2.ZERO
	fase_alterada.emit(4)
	morreu.emit()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 2.0)
	tween.tween_callback(queue_free)


# ------------------------------------------------------------------ desenho

func _corpo() -> Color:
	if _piscar > 0.0:
		return Color("#F4E8C9")
	# Os tons escuros do TDE1: "coloração quase negra com faixas amareladas
	# nos flancos" (seção 2). Cada fase escurece um passo.
	match fase:
		Fase.UM:
			return Color("#2A3A32")
		Fase.DOIS:
			return Color("#222F29")
		_:
			return Color("#1A2620")


func _draw() -> void:
	if _bloqueou > 0.0:
		draw_arc(Vector2.ZERO, 40.0, 0, TAU, 32,
				Color(0xF4, 0xE8, 0xC9, minf(_bloqueou * 3.0, 0.85)), 2.5, true)

	if estado == Estado.TELEGRAFIANDO:
		_desenhar_telegrafia()
	if estado == Estado.SUBMERSO:
		_desenhar_submerso()
		return

	_desenhar_corpo()


func _desenhar_telegrafia() -> void:
	var t := clampf(_tempo / _tempo_telegrafia(), 0.0, 1.0)
	var cor := Color(0xF8, 0x78, 0x63)
	match ataque_atual:
		"investida":
			# corredor reto: onde ele vai passar
			var fim := _direcao * ALCANCE_INVESTIDA
			for i in 6:
				var f := float(i) / 6.0
				draw_line(_direcao * (30 + f * ALCANCE_INVESTIDA) + Vector2(0, -10),
						_direcao * (30 + f * ALCANCE_INVESTIDA) + Vector2(0, 10),
						Color(cor, 0.10 + 0.28 * t), 2.0, true)
			draw_line(Vector2.ZERO, fim, Color(cor, 0.20 + 0.4 * t), 3.0, true)
		"mordida":
			draw_arc(Vector2.ZERO, 46.0, 0, TAU, 24, Color(cor, 0.2 + 0.5 * t), 2.0, true)
		"varredura":
			# arco de meio círculo: avisa que sair de lado não resolve
			var a0 := _direcao.angle() - PI * 0.5
			draw_arc(Vector2.ZERO, 88.0, a0, a0 + PI, 28,
					Color(cor, 0.22 + 0.45 * t), 3.0, true)
		"submersao":
			for i in 4:
				var r := 20.0 + fmod(t * 70.0 + float(i) * 18.0, 70.0)
				draw_arc(Vector2.ZERO, r, 0, TAU, 24,
						Color(0x63, 0xB3, 0x9A, (1.0 - r / 90.0) * 0.6), 2.0, true)


func _desenhar_submerso() -> void:
	var r := 34.0 + sin(_tempo_submerso * 8.0) * 4.0
	draw_arc(Vector2.ZERO, r, 0, TAU, 28, Color(0x63, 0xB3, 0x9A, 0.5), 2.0, true)
	for i in 5:
		var a := float(i) / 5.0 * TAU + _tempo_submerso * 2.0
		draw_circle(Vector2(cos(a), sin(a)) * r * 0.8, 2.0,
				Color(0xF4, 0xE8, 0xC9, 0.4))


## Jacaré de perfil, virado para _direcao. Formas geométricas: focinho longo,
## cristas pós-orbitais e cauda — a anatomia do documento, sem arte final.
func _desenhar_corpo() -> void:
	var corpo := _corpo()
	var noite := Color("#101D24")
	var ang: float = _direcao.angle()
	var e: float = 1.0
	if fase == Fase.TRES:
		e = 1.12

	# cauda: dois segmentos, o segundo mais fino
	var cauda1: Vector2 = -_direcao * 46.0 * e
	var cauda2: Vector2 = -_direcao.rotated(0.35) * 78.0 * e
	draw_line(Vector2.ZERO, cauda1, corpo.darkened(0.12), 20.0 * e, true)
	draw_line(cauda1, cauda2, corpo.darkened(0.2), 12.0 * e, true)

	# tronco
	var frente: Vector2 = _direcao * 26.0 * e
	draw_line(-_direcao * 30.0 * e, frente, corpo, 26.0 * e, true)
	draw_arc(Vector2.ZERO, 13.0 * e, 0, TAU, 24, corpo, 1.0, true)

	# faixas amareladas nos flancos (seção 2)
	for i in 4:
		var t := -0.55 + float(i) * 0.3
		var c: Vector2 = _direcao * (t * 34.0 * e) + _direcao.rotated(PI * 0.5) * 8.0 * e
		draw_circle(c, 2.4 * e, Color(0xB8, 0x87, 0x3F, 0.85))

	# cabeça e focinho exagerado
	var cab: Vector2 = frente + _direcao * 8.0 * e
	draw_circle(cab, 12.0 * e, corpo.lightened(0.05))
	var focinho: Vector2 = cab + _direcao * 17.0 * e
	draw_line(cab, focinho, corpo.lightened(0.05), 13.0 * e, true)
	draw_circle(focinho, 6.5 * e, corpo.darkened(0.08))
	draw_arc(focinho, 6.5 * e, 0, TAU, 16, noite, 1.2, true)

	# cristas pós-orbitais
	var lateral: Vector2 = _direcao.rotated(PI * 0.5)
	for sinal in [-1.0, 1.0]:
		var p: Vector2 = cab + lateral * (7.0 * e * sinal) - _direcao * 3.0 * e
		draw_colored_polygon(PackedVector2Array([
			p, p + lateral * (4.0 * e * sinal) - _direcao * 5.0 * e,
			p + lateral * (4.5 * e * sinal) + _direcao * 1.0 * e,
		]), corpo.darkened(0.3))

	# olhos amarelos com pupila vertical
	for sinal in [-1.0, 1.0]:
		var olho: Vector2 = cab + lateral * (6.0 * e * sinal) + _direcao * 2.0 * e
		draw_circle(olho, 3.0 * e, Color("#E9B96E"))
		draw_line(olho + Vector2(0, -2.0 * e), olho + Vector2(0, 2.0 * e), noite, 1.2, true)

	# patas curtas em quatro pontos
	for i in 4:
		var t := -0.5 + float(i) * 0.34
		var base: Vector2 = _direcao * (t * 30.0 * e)
		for sinal in [-1.0, 1.0]:
			var pe: Vector2 = base + lateral * (10.0 * e * sinal)
			draw_line(pe, pe + Vector2(0, 6.0 * e), corpo.darkened(0.35), 5.0 * e, true)

	# dentes: só na telegrafia da mordida
	if estado == Estado.TELEGRAFIANDO and ataque_atual == "mordida":
		for i in 4:
			var d: Vector2 = focinho + _direcao.rotated(PI * 0.5) * (float(i) - 1.5) * 3.0
			draw_line(d, d + _direcao * 3.0, Color("#F4E8C9"), 1.0, true)

	# rabo de fúria: brilho coral na fase 3
	if fase == Fase.TRES:
		var pulso := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 90.0)
		draw_arc(Vector2.ZERO, 34.0 * e, 0, TAU, 28,
				Color(0xF8, 0x78, 0x63, 0.12 + 0.12 * pulso), 2.0, true)
