extends CharacterBody2D
## Peixe elétrico (Porakê) — ameaça da fase 1 (E13)
##
## É um inimigo EVITÁVEL, não derrotável. Isso é uma escolha de design, não
## uma etapa inacabada: nem todo perigo se resolve com mordida. A fase 1 tem
## um só botão de violência (a mordida) e precisa ensinar que ele não é a
## resposta para tudo. O jogador aprende a LER o perigo em vez de atacá-lo.
##
## Por que ele não pode ser morto: se pudesse, o jogador limparia o rio e a
## travessia viraria tarefa. Permanecendo vivo, cada volta pelo rio é a mesma
## decisão — e o desbloqueio do nado muda a forma de atravessar o MESMO
## perigo, que é o que faz a habilidade nova ser sentida.
##
## Comportamento: patrulha em arco entre dois pontos e descarrega ao se
## aproximar. O raio de descarga é visualmente anunciado (anel âmbar) antes
## de sair, para dar tempo de sair de perto.

signal descarga(dano: int)

@export var ponto_a: Vector2 = Vector2.ZERO
@export var ponto_b: Vector2 = Vector2.ZERO
@export var velocidade: float = 62.0
## Distância a que ele começa a carregar a descarga.
@export var raio_aviso: float = 62.0
## Distância do choque propriamente dito.
@export var raio_descarga: float = 44.0
@export var dano: int = 1
@export var intervalo_descarga: float = 2.2

enum Estado { NADANDO, CARREGANDO, DESCARGANDO }

var estado: Estado = Estado.NADANDO
var _alvo: Node2D
var _tempo: float = 0.0
var _indo_para_b: bool = true
var _recarga: float = 0.0
var _flash: float = 0.0
var _brilho: float = 0.0
var _percepcao = load("res://scripts/game/percepcao.gd")

const NOITE := Color("#101D24")
const AGUA := Color("#0E5763")
const FOLHA := Color("#63B39A")
const MARFIM := Color("#F4E8C9")
const AMBAR := Color("#E9B96E")
const CORAL := Color("#F87863")


func _ready() -> void:
	add_to_group("ameaca")
	add_to_group("peixe_eletrico")
	if ponto_a == Vector2.ZERO and ponto_b == Vector2.ZERO:
		ponto_a = global_position
		ponto_b = global_position + Vector2(90, 0)
	_alvo = _achar_jogador()


func _achar_jogador() -> Node2D:
	var atual: Node = self
	while atual != null:
		var p := atual.get_node_or_null("Player")
		if p is Node2D:
			return p
		atual = atual.get_parent()
	var lista := get_tree().get_nodes_in_group("player")
	return lista[0] as Node2D if not lista.is_empty() else null


func _physics_process(delta: float) -> void:
	_tempo += delta
	_recarga = maxf(_recarga - delta, 0.0)
	_flash = maxf(_flash - delta, 0.0)
	_brilho = 0.5 + 0.5 * sin(_tempo * 7.0)

	if _alvo == null:
		_alvo = _achar_jogador()

	match estado:
		Estado.NADANDO:
			_patrulhar(delta)
			_olhar_para_o_jogador()
		Estado.CARREGANDO:
			# encara e carrega: o anel âmbar cresce antes do choque
			if _tempo >= 0.55:
				_estado_descarga()
		Estado.DESCARGANDO:
			velocity = Vector2.ZERO
			if _tempo >= 0.28:
				estado = Estado.NADANDO
				_tempo = 0.0
				_recarga = intervalo_descarga

	# empurrão suave em direção ao alvo de patrulha
	move_and_slide()
	queue_redraw()


func _patrulhar(_delta: float) -> void:
	var alvo := ponto_b if _indo_para_b else ponto_a
	var para := alvo - global_position
	if para.length() < 12.0:
		_indo_para_b = not _indo_para_b
		alvo = ponto_b if _indo_para_b else ponto_a
		para = alvo - global_position
	velocity = para.normalized() * velocidade


func _olhar_para_o_jogador() -> void:
	if _alvo == null or _recarga > 0.0:
		return
	# CAMUFLAGEM: ele não começa a carregar contra quem não vê.
	# Isto NÃO interrompe uma carga já iniciada: o peixe é um animal que
	# descarrega por reflexo — quem entrou no raio antes de sumir leva.
	if not _percepcao.pode_ver(_alvo):
		return
	if global_position.distance_to(_alvo.global_position) <= raio_aviso:
		estado = Estado.CARREGANDO
		_tempo = 0.0
		velocity = Vector2.ZERO


func _estado_descarga() -> void:
	estado = Estado.DESCARGANDO
	_tempo = 0.0
	_flash = 0.3
	if _alvo == null:
		return
	if global_position.distance_to(_alvo.global_position) <= raio_descarga:
		var vitais := _alvo.get_node_or_null("Vitals")
		if vitais and vitais.has_method("forcar_dano"):
			vitais.forcar_dano(dano)
			vitais.ficar_invencivel(0.8)
		descarga.emit(dano)


# ------------------------------------------------------------------ desenho

func _draw() -> void:
	var corpo := AGUA.lightened(0.25)
	# anel de aviso: é a única chance do jogador de sair de perto
	if estado == Estado.CARREGANDO:
		var t: float = clampf(_tempo / 0.55, 0.0, 1.0)
		draw_arc(Vector2.ZERO, raio_descarga, 0, TAU, 32,
				Color(AMBAR, 0.25 + 0.5 * t), 2.0, true)
		draw_arc(Vector2.ZERO, raio_descarga * t, 0, TAU, 32,
				Color(AMBAR, 0.6), 1.5, true)
	if estado == Estado.DESCARGANDO:
		for i in 3:
			draw_arc(Vector2.ZERO, raio_descarga * (0.6 + 0.2 * i), 0, TAU, 32,
					Color(FOLHA, 0.55 - 0.15 * i), 2.0, true)

	# corpo do peixe: fuso alongado
	var p := Vector2(12, 0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-14, 0), Vector2(0, -7), p, Vector2(0, 7)
	]), corpo)
	# cauda
	draw_colored_polygon(PackedVector2Array([
		Vector2(-14, 0), Vector2(-21, -6), Vector2(-21, 6)
	]), corpo.darkened(0.2))
	# olho
	draw_circle(Vector2(7, -2), 2.0, NOITE)

	# carga elétrica: arcos curtos no corpo
	var carga := 1.0 if estado == Estado.CARREGANDO else (0.7 if _flash > 0 else 0.0)
	if carga > 0.0:
		for i in 4:
			var y := -6.0 + i * 4.0
			var x := -8.0 + fmod(_tempo * 90.0 + i * 13.0, 16.0)
			draw_line(Vector2(x, y), Vector2(x + 5, y - 2),
					Color(AMBAR, carga * (0.5 + 0.5 * _brilho)), 1.2, true)

	# aleta dorsal
	draw_colored_polygon(PackedVector2Array([
		Vector2(-4, -7), Vector2(2, -14), Vector2(6, -6)
	]), corpo.darkened(0.12))

	if estado == Estado.CARREGANDO:
		draw_arc(Vector2.ZERO, 26.0, 0, TAU, 24, Color(MARFIM, 0.35), 1.0, true)


## Este inimigo não tem vida e não recebe dano: é o ponto da fase 1.
func receber_dano(_q: int, _d: Vector2 = Vector2.ZERO) -> void:
	_flash = 0.18
	queue_redraw()
