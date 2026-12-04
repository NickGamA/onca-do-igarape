extends CharacterBody2D
## Sucuri Territorial — minichefe (E08, ampliado na E08b)
##
## Seção 5.2 do TDE1, mais o que a Helen pediu na revisão:
##   - mais vida (a luta estava fácil)
##   - um ataque de CAPTURA (hit kill) que só aparece abaixo de 40% de vida
##
## O CICLO (documento):
##   OBSERVAÇÃO (2,0 s)  guarda alta      jogador se aproxima
##   TELEGRAFIA  (1,5 s) ondas no chão    direção trava aqui
##   BOTE                linha reta       esquivar no flanco
##   RECUPERAÇÃO (2,0 s) dorso exposto    mordida carregada, dano dobrado
##
## O que a captura acrescenta (pedido da Helen):
##   Abaixo de 40% de vida, a Sucuri troca o bote pela ENROSCADA: ela se
##   projeta para frente, e o acerto não causa dano — prende Luma. Presa, o
##   jogador tem 4 tentativas de escapar, cada uma custando 20 de fôlego.
##   Cada segundo presa causa 1 de dano. Sem fôlego para tentar, ele aperta
##   mais rápido: a captura é uma contagem regressiva, não um hit kill seco.
##
## Por que ela é justa em vez de arbitrária: mesmos 1,5 s de telegrafia, e as
## ondas de choque ficam mais densas e vermelhas, avisando que o ataque mudou.
## Quem lê o aviso ainda pode ser pego, mas tem a mecânica de escape. Hit kill
## sem saída seria frustração; contagem regressiva é tensão.

signal vida_alterada(atual: int, maxima: int)
signal fase_alterada(fase_nome: String)
signal telegrafia_iniciada(direcao: Vector2)
signal bote_iniciado(direcao: Vector2)
signal janela_punicao_aberta
signal capturou_jogador
signal jogador_escapou
signal morreu

enum Fase { OBSERVACAO, TELEGRAFIA, BOTE, RECUPERACAO, ENROSCADA, MORTO }
enum Ataque { BOTE, ENROSCADA, RAPIDO }

const NOME_FASE := {
	Fase.OBSERVACAO: "observacao",
	Fase.TELEGRAFIA: "telegrafia",
	Fase.BOTE: "bote",
	Fase.RECUPERACAO: "recuperacao",
	Fase.ENROSCADA: "enroscada",
	Fase.MORTO: "morto",
}

## Tempos EXATOS da seção 5.2 do TDE1.
const T_OBSERVACAO := 2.0
const T_TELEGRAFIA := 1.5
const T_RECUPERACAO := 2.0

## Fase 2: abaixo desta fração de vida, a Sucuri ganha a ENROSCADA.
const LIMIAR_ENROSCADA := 0.40
## Distância em que ela usa o ATAQUE RÁPIDO: quem chega perto sem esperar o
## bote leva uma cabeçada imediata. É o que impede o jogador de ficar colado
## nela batendo — antes ela ficava parada e virava saco de pancada.
const RAIO_ATAQUE_RAPIDO := 52.0
## Telegrafia curta do ataque rápido: 0,35 s. Justo o bastante para quem está
## atento sair, curto o bastante para não ser um bote.
const T_TELEGRAFIA_RAPIDA := 0.35
const VEL_ATAQUE_RAPIDO := 260.0
const ALCANCE_ATAQUE_RAPIDO := 70.0

const VEL_BOTE := 420.0
const VEL_ENROSCADA := 470.0
## Antes 26: ela mal se mexia e dava tempo de bater à vontade.
const VEL_OBSERVACAO := 95.0
const ALCANCE_BOTE := 210.0
const ALCANCE_ENROSCADA := 230.0

## Captura: o que transforma o "hit kill" em desafio com saída.
## Balanceamento da captura.
##
## A primeira versão era morte garantida: 4 tentativas x 20 de fôlego = 80,
## mas cada tentativa reiniciava a pausa de recuperação, e o aperto matava
## antes de o fôlego voltar. Na prática, "hit kill" mesmo — só que lento.
##
## Agora: 3 tentativas x 12 de fôlego = 36, com 1,2 s entre tentativas, o que
## dá tempo de a barra subir. O aperto causa 1 de dano a cada 1,6 s, então a
## captura dura no máximo ~3,5 s e tira 2 de vida de quem não reage.
const TENTATIVAS_ESCAPE := 3
const FOLEGO_POR_ESCAPE := 12.0
const INTERVALO_APERTO := 1.6
const DANO_APERTAR := 1
const T_RECUPERACAO_POS_CAPTURA := 2.5

@export var vida_maxima: int = 18
@export var dano_bote: int = 1
var _percepcao = load("res://scripts/game/percepcao.gd")
## Último ponto em que ela sentiu Luma. Ela caça pelo cheiro e pela vibração:
## camuflada, mira aqui. Ver scripts/game/percepcao.gd.
var _ultima_conhecida: Vector2 = Vector2.ZERO
@export var raio_ameaca: float = 150.0

var vida: int = 18
var fase: Fase = Fase.OBSERVACAO
var vivo: bool = true
var ataque: Ataque = Ataque.BOTE
## Dano multiplicado na janela (E08 era 2; a luta agora é mais longa, então 3).
var multiplicador_punicao: int = 3

var capturando: bool = false
var tentativas_restantes: int = 0

var _tempo: float = 0.0
var _tempo_janela: float = T_RECUPERACAO
var _tempo_telegrafia: float = T_TELEGRAFIA
var _direcao_bote: Vector2 = Vector2.RIGHT
var _origem_bote: Vector2 = Vector2.ZERO
var _jogador: Node2D
var _piscar: float = 0.0
var _ondulacao: float = 0.0
var _tempo_aperto: float = 0.0
var _semente: int = 1234567
## Impede que o mesmo bote cause dano mais de uma vez.
var _ja_acertou_bote: bool = false
var _turnos_abaixo_40: int = 0
## Tempo restante do aviso visual de "golpe bloqueado".
var _bloqueou: float = 0.0
var janela_aberta: bool = false


func _ready() -> void:
	add_to_group("inimigo")
	add_to_group("chefe")
	vida = vida_maxima
	_jogador = _achar_jogador()
	fase_alterada.emit(NOME_FASE[fase])


## get_current_scene() devolve nulo em teste headless (-s) — mesmo erro que
## cometi no RastroSensorial da E04. Sobe pela árvore e cai no grupo "player".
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
	_ondulacao += delta

	match fase:
		Fase.OBSERVACAO:
			_fase_observacao(delta)
		Fase.TELEGRAFIA:
			_fase_telegrafia()
		Fase.BOTE:
			_fase_bote(delta)
		Fase.RECUPERACAO:
			_fase_recuperacao()
		Fase.ENROSCADA:
			if capturando:
				_fase_presa(delta)
			else:
				_fase_avancando(delta)

	move_and_slide()
	queue_redraw()


# ----------------------------------------------------------------- fases

func _fase_observacao(delta: float) -> void:
	if _jogador:
		var para := _jogador.global_position - global_position
		if para.length() > raio_ameaca * 0.9:
			velocity = para.normalized() * VEL_OBSERVACAO
		else:
			velocity = velocity.move_toward(Vector2.ZERO, 200.0 * delta)

	if _jogador == null:
		return

	var dist := _jogador.global_position.distance_to(global_position)

	# Perto demais: cabeçada imediata. Ela NÃO fica esperando ser batida.
	if dist <= RAIO_ATAQUE_RAPIDO:
		_entrar_ataque_rapido()
		return

	if _tempo >= T_OBSERVACAO and dist <= raio_ameaca:
		_entrar_telegrafia()


## Cabeçada de curta distância. Telegrafia de 0,35 s e avanço curto.
func _entrar_ataque_rapido() -> void:
	ataque = Ataque.RAPIDO
	fase = Fase.TELEGRAFIA
	_tempo = 0.0
	_tempo_telegrafia = T_TELEGRAFIA_RAPIDA
	velocity = Vector2.ZERO
	if _jogador:
		_direcao_bote = (_jogador.global_position - global_position).normalized()
	fase_alterada.emit(NOME_FASE[fase])
	telegrafia_iniciada.emit(_direcao_bote)


func _entrar_telegrafia() -> void:
	if _jogador == null:
		_jogador = _achar_jogador()
	if _jogador == null:
		fase = Fase.OBSERVACAO
		_tempo = 0.0
		return

	fase = Fase.TELEGRAFIA
	_tempo = 0.0
	_tempo_telegrafia = T_TELEGRAFIA
	velocity = Vector2.ZERO
	_direcao_bote = (_jogador.global_position - global_position).normalized()

	ataque = Ataque.BOTE
	if enroscada_disponivel():
		# Alterna a cada 2 avisos abaixo de 40%. Antes era sorteio com
		# semente, e o efeito prático era a Helen nunca ver a enroscada:
		# o jogador não pode "descobrir" uma mecânica que depende de sorte.
		# A cada 2 ciclos, um é enroscada — previsível o bastante para
		# aprender, irregular o bastante para não decorar.
		_turnos_abaixo_40 += 1
		if _turnos_abaixo_40 % 2 == 1:
			ataque = Ataque.ENROSCADA

	fase_alterada.emit(NOME_FASE[fase])
	telegrafia_iniciada.emit(_direcao_bote)


func _fase_telegrafia() -> void:
	velocity = Vector2.ZERO
	if _tempo >= _tempo_telegrafia:
		_tempo = 0.0
		_origem_bote = global_position
		_ja_acertou_bote = false
		if ataque == Ataque.ENROSCADA:
			fase = Fase.ENROSCADA
		else:
			# BOTE e RAPIDO usam a mesma fase de avanço, com alcances diferentes
			fase = Fase.BOTE
		fase_alterada.emit(NOME_FASE[fase])
		bote_iniciado.emit(_direcao_bote)


func _fase_bote(_delta: float) -> void:
	if _jogador != null and not _percepcao.camuflada(_jogador):
		_ultima_conhecida = _jogador.global_position
	var vel := VEL_ATAQUE_RAPIDO if ataque == Ataque.RAPIDO else VEL_BOTE
	velocity = _direcao_bote * vel
	var percorrido := global_position.distance_to(_origem_bote)

	# Um bote acerta UMA vez. Sem esta trava, o corpo parado sobre o jogador
	# chamava receber_dano() a cada frame (3 frames = 3 de vida = morte), e
	# era isso que parecia "hit kill" no bote.
	var mira: Vector2 = _percepcao.posicao_mira(_jogador, _ultima_conhecida) \
			if _jogador else Vector2.ZERO
	if _jogador and not _ja_acertou_bote and global_position.distance_to(mira) < 24.0 \
			and global_position.distance_to(_jogador.global_position) < 26.0:
		_ja_acertou_bote = true
		var vitais := _jogador.get_node_or_null("Vitals")
		if vitais and vitais.has_method("receber_dano"):
			vitais.receber_dano(dano_bote)
			vitais.ficar_invencivel(0.6)
			_jogador.global_position += (global_position - _jogador.global_position).normalized() * 14.0

	var alcance := ALCANCE_ATAQUE_RAPIDO if ataque == Ataque.RAPIDO else ALCANCE_BOTE
	if percorrido >= alcance or _tempo >= 1.2:
		_abrir_janela(T_RECUPERACAO)


## Avanço da enroscada — persegue de leve, diferente do bote reto.
func _fase_avancando(_delta: float) -> void:
	if _jogador:
		_direcao_bote = _direcao_bote.lerp(
				(_jogador.global_position - global_position).normalized(), 0.06).normalized()
	velocity = _direcao_bote * VEL_ENROSCADA
	var percorrido := global_position.distance_to(_origem_bote)

	if _jogador and global_position.distance_to(_jogador.global_position) < 30.0:
		_iniciar_captura()
		return

	if percorrido >= ALCANCE_ENROSCADA or _tempo >= 1.1:
		_abrir_janela(T_RECUPERACAO_POS_CAPTURA)


func _abrir_janela(duracao: float) -> void:
	fase = Fase.RECUPERACAO
	_tempo = 0.0
	_tempo_janela = duracao
	velocity = Vector2.ZERO
	janela_aberta = true
	fase_alterada.emit(NOME_FASE[fase])
	janela_punicao_aberta.emit()


func _fase_recuperacao() -> void:
	velocity = velocity.move_toward(Vector2.ZERO, 900.0)
	if _tempo >= _tempo_janela:
		_tempo_janela = T_RECUPERACAO
		janela_aberta = false
		fase = Fase.OBSERVACAO
		_tempo = 0.0
		fase_alterada.emit(NOME_FASE[fase])


# ----------------------------------------------------------------- captura

func _iniciar_captura() -> void:
	capturando = true
	_ja_acertou_bote = true
	tentativas_restantes = TENTATIVAS_ESCAPE
	_tempo_aperto = 0.0
	velocity = Vector2.ZERO
	fase = Fase.ENROSCADA
	fase_alterada.emit("capturada")
	capturou_jogador.emit()


func _fase_presa(delta: float) -> void:
	velocity = Vector2.ZERO
	_tempo_aperto += delta
	# Aperto: dano a cada segundo presa. É a contagem regressiva.
	while _tempo_aperto >= INTERVALO_APERTO:
		_tempo_aperto -= INTERVALO_APERTO
		var vitais := _jogador.get_node_or_null("Vitals") if _jogador else null
		if vitais and vitais.has_method("forcar_dano"):
			vitais.forcar_dano(DANO_APERTAR)


## Tentativa de escapar. Custa fôlego. Devolve true se contou.
func tentar_escapar() -> bool:
	if not capturando:
		return false
	var vitais := _jogador.get_node_or_null("Vitals") if _jogador else null
	if vitais == null:
		return false

	# O escape gasta com drenagem direta, e não com gastar_folego(): este
	# ultimo abriria a pausa de 0,35 s e, repetido a cada tentativa, impedia
	# a barra de voltar durante toda a captura.
	if vitais.folego < FOLEGO_POR_ESCAPE:
		# Sem fôlego a tentativa falha e o aperto aperta na hora. O dano é
		# aplicado IGNORANDO invencibilidade: durante a captura o i-frame da
		# esquiva não deve proteger, senão o jogador fica imune preso.
		if vitais.has_method("forcar_dano"):
			vitais.forcar_dano(DANO_APERTAR)
		elif vitais.has_method("receber_dano"):
			vitais.receber_dano(DANO_APERTAR)
		_tempo_aperto = 0.0
		return false

	vitais.folego -= FOLEGO_POR_ESCAPE
	vitais.folego_alterado.emit(vitais.folego, vitais.folego_maximo)

	tentativas_restantes -= 1
	if tentativas_restantes <= 0:
		_soltar()
	return true


func _soltar() -> void:
	capturando = false
	if _jogador:
		var para := _jogador.global_position - global_position
		if para.length() < 1.0:
			para = Vector2.DOWN
		_jogador.global_position += para.normalized() * 34.0
	jogador_escapou.emit()
	_abrir_janela(T_RECUPERACAO_POS_CAPTURA)


# ----------------------------------------------------------------- dano

func receber_dano(quantidade: int, _direcao: Vector2 = Vector2.ZERO) -> void:
	if fase == Fase.MORTO:
		return
	# Presa, a Sucuri não pode ser atacada: primeiro é preciso escapar.
	if _bloqueou > 0.0:
		# Escudo: o golpe foi absorvido. Feedback obrigatório, senão o jogador
		# acha que o golpe não registrou.
		draw_arc(Vector2.ZERO, 24.0, 0, TAU, 24,
				Color(0xF4, 0xE8, 0xC9, _bloqueou * 2.0), 2.0, true)

	if capturando:
		return

	# REGRA NOVA: a Sucuri só pode ser ferida na janela de punição.
	# Antes qualquer golpe tirava vida e a devolvia à observação, então dava
	# para vencê-la no soco sem esperar o ciclo. Agora bater fora da janela
	# não faz dano — ela é uma parede de escamas até se expor.
	if not janela_aberta:
		_piscar = 0.10
		_bloqueou = 0.25
		return

	var multiplicador := multiplicador_punicao
	vida = maxi(vida - quantidade * multiplicador, 0)
	_piscar = 0.18
	vida_alterada.emit(vida, vida_maxima)

	if vida <= 0:
		_morrer()
		return

	queue_redraw()


func _morrer() -> void:
	fase = Fase.MORTO
	vivo = false
	capturando = false
	janela_aberta = false
	velocity = Vector2.ZERO
	fase_alterada.emit(NOME_FASE[fase])
	morreu.emit()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 1.2)
	tween.tween_callback(queue_free)


func fracao_vida() -> float:
	return float(vida) / float(maxi(vida_maxima, 1))


func enroscada_disponivel() -> bool:
	return fracao_vida() <= LIMIAR_ENROSCADA and fase != Fase.MORTO


# ----------------------------------------------------------------- desenho

func _draw() -> void:
	# Escudo de bloqueio: o golpe foi absorvido. Feedback obrigatório, senão
	# o jogador acha que o golpe não registrou.
	if _bloqueou > 0.0:
		draw_arc(Vector2.ZERO, 24.0, 0, TAU, 24,
				Color(0xF4, 0xE8, 0xC9, minf(_bloqueou * 3.0, 0.9)), 2.0, true)

	var tensao := 0.0
	if fase == Fase.TELEGRAFIA:
		tensao = clampf(_tempo / T_TELEGRAFIA, 0.0, 1.0)

	# Ondas de choque. Quando a enroscada está disponível, ficam mais densas
	# e mais quentes: é o aviso de que o ataque mudou de espécie.
	if fase == Fase.TELEGRAFIA:
		var densas := ataque == Ataque.ENROSCADA
		var n := 5 if densas else 3
		var cor := Color(0xF8, 0x78, 0x63) if densas else Color(0xC2, 0x4E, 0x3C)
		var vel := 2.2 if densas else 1.6
		for i in n:
			var t := fmod(_ondulacao * vel + float(i) / float(n), 1.0)
			draw_arc(Vector2(0, 4), 18.0 + t * 74.0, 0, TAU, 30,
					Color(cor, (1.0 - t) * 0.6), 2.0, true)

	if _bloqueou > 0.0:
		# Escudo: o golpe foi absorvido. Feedback obrigatório, senão o jogador
		# acha que o golpe não registrou.
		draw_arc(Vector2.ZERO, 24.0, 0, TAU, 24,
				Color(0xF4, 0xE8, 0xC9, _bloqueou * 2.0), 2.0, true)

	if capturando:
		var r := 26.0 + sin(_ondulacao * 9.0) * 2.0
		draw_arc(Vector2.ZERO, r, 0, TAU, 30, Color(0xF8, 0x78, 0x63, 0.85), 2.0, true)
		draw_arc(Vector2.ZERO, r + 5.0, 0, TAU, 30, Color(0xF8, 0x78, 0x63, 0.32), 1.5, true)

	if fase in [Fase.OBSERVACAO, Fase.TELEGRAFIA, Fase.RECUPERACAO]:
		_desenhar_enrolada(tensao)
	else:
		_desenhar_estendida()


func _cor_corpo() -> Color:
	if _piscar > 0.0:
		return Color("#F4E8C9")
	# Abaixo de 40% o corpo escurece — mas a mudança também aparece no
	# comportamento e nas ondas, então a cor nunca é o único aviso (seção 3.4).
	if enroscada_disponivel():
		return Color("#2E3F32")
	return Color("#2A4A38") if fase == Fase.OBSERVACAO else Color("#3E5F45")


func _desenhar_enrolada(tensao: float) -> void:
	var noite := Color("#101D24")
	var corpo := _cor_corpo()
	for i in 3:
		var raio := (20.0 - i * 4.5) * (1.0 - tensao * 0.18)
		draw_arc(Vector2(tensao * 1.5, 0), raio, 0.35, TAU - 0.15, 22, corpo, 4.0, true)

	for i in 6:
		var ang := float(i) * 1.05 + 0.4
		var r := 17.0 + sin(float(i) * 2.3) * 3.0
		draw_circle(Vector2(cos(ang), sin(ang)) * r, 2.1, Color(0x8C, 0xA8, 0x7A, 0.85))

	var frente := Vector2(0, -6)
	if fase == Fase.TELEGRAFIA:
		frente = Vector2(tensao * 3.0, -6 - tensao * 4.0)
	draw_circle(frente, 7.5, corpo.darkened(0.15))
	draw_arc(frente, 7.5, 0, TAU, 16, noite, 1.5, true)

	var cor_olho := Color("#F87863") if fase == Fase.TELEGRAFIA else Color("#E9B96E")
	draw_circle(frente + Vector2(-3.0, -2.0), 1.4, cor_olho)
	draw_circle(frente + Vector2(3.0, -2.0), 1.4, cor_olho)

	if fase == Fase.TELEGRAFIA:
		var topo := frente + Vector2(0, -9 - tensao * 5.0)
		draw_line(frente + Vector2(0, -7), topo, Color("#C24E3C"), 1.2, true)
		draw_line(topo, topo + Vector2(-2.5, -3), Color("#C24E3C"), 1.0, true)
		draw_line(topo, topo + Vector2(2.5, -3), Color("#C24E3C"), 1.0, true)


func _desenhar_estendida() -> void:
	var noite := Color("#101D24")
	var corpo := _cor_corpo()
	var cabeca := global_position + _direcao_bote * 26.0
	var cauda := -_direcao_bote * 22.0

	draw_line(cauda, _direcao_bote * 22.0, corpo, 9.0, true)
	draw_line(cauda * 1.4, _direcao_bote * 8.0, corpo.darkened(0.25), 6.0, true)

	for i in 5:
		var t := -0.7 + float(i) * 0.35
		draw_circle(_direcao_bote * (t * 26.0), 2.0, Color(0x8C, 0xA8, 0x7A, 0.8))

	var local_cabeca := to_local(cabeca)
	draw_circle(local_cabeca, 7.0, corpo.darkened(0.1))
	draw_arc(local_cabeca, 7.0, 0, TAU, 16, noite, 1.5, true)
	draw_circle(local_cabeca + _direcao_bote.rotated(-1.1) * 4.0, 1.4, Color("#F87863"))
	draw_circle(local_cabeca + _direcao_bote.rotated(1.1) * 4.0, 1.4, Color("#F87863"))

	for i in 3:
		var t := 0.35 + float(i) * 0.25
		draw_circle(-_direcao_bote * (18.0 * t + 6.0), 5.0 - i,
				Color(0xF8, 0x78, 0x63, 0.16))
