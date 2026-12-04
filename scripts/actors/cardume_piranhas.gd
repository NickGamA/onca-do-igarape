extends CharacterBody2D
## Cardume de piranhas — ameaça da fase 1 (E13)
##
## Segundo inimigo NÃO derrotável da fase 1, e com uma lógica diferente do
## peixe elétrico: o peixe é territorial e estacionário, o cardume PERSEGUE.
## Um ensina a desviar, o outro ensina a correr. Juntos, cobrem as duas
## respostas possíveis a um perigo que não se mata.
##
## Regra que faz o cardume ser justo: ele desiste. Depois de perseguir por
## alguns segundos ele perde o interesse e volta ao redor do ninho. Sem isso
## o jogador seria perseguido até a morte por um inimigo que não pode matar —
## isso não é tensão, é execução.
##
## O cardume é UM corpo: são várias piranhas desenhadas, com uma área de
## dano só. Sete corpos com sete colisões seria caro e o resultado na tela
## seria o mesmo.

signal mordida(dano: int)

@export var centro: Vector2 = Vector2.ZERO
@export var raio_ninho: float = 34.0
@export var raio_percepcao: float = 120.0
@export var raio_mordida: float = 22.0
@export var velocidade: float = 78.0
@export var tempo_desespera: float = 3.4
@export var dano: int = 1
## Quantas piranhas desenhar no cardume.
@export var individuos: int = 9

enum Estado { RONDA, PERSEGUINDO, DESISTINDO }

var estado: Estado = Estado.RONDA
var _alvo: Node2D
var _tempo: float = 0.0
var _tempo_perseguindo: float = 0.0
var _angulo: float = 0.0
var _recarga: float = 0.0
var _flash: float = 0.0
var _corpos: Array = []
var _percepcao = load("res://scripts/game/percepcao.gd")

const NOITE := Color("#101D24")
const AGUA := Color("#0E5763")
const MARFIM := Color("#F4E8C9")
const AMBAR := Color("#E9B96E")
const CORAL := Color("#F87863")


func _ready() -> void:
	add_to_group("ameaca")
	add_to_group("cardume")
	if centro == Vector2.ZERO:
		centro = global_position
	_alvo = _achar_jogador()
	# posições fixas das piranhas dentro do cardume (não sorteia por frame,
	# senão o cardume ferve e perde a forma)
	for i in individuos:
		var a: float = TAU * float(i) / float(maxi(individuos, 1))
		var r: float = 6.0 + 7.0 * (float(i % 3) / 2.0)
		_corpos.append(Vector2(cos(a) * r, sin(a) * r * 0.75))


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
	if _alvo == null:
		_alvo = _achar_jogador()
	var dist := 9999.0
	if _alvo:
		dist = global_position.distance_to(_alvo.global_position)

	match estado:
		Estado.RONDA:
			# gira em torno do ninho, devagar
			_angulo += delta * 0.8
			var alvo_pos: Vector2 = centro + Vector2(
					cos(_angulo) * raio_ninho, sin(_angulo) * raio_ninho * 0.6)
			velocity = (alvo_pos - global_position).normalized() * velocidade * 0.45
			# CAMUFLAGEM: um cardume caça imagem, não calor. Camuflada,
			# Luma simplesmente não está lá para ele.
			if _alvo and dist <= raio_percepcao and _percepcao.pode_ver(_alvo):
				estado = Estado.PERSEGUINDO
				_tempo_perseguindo = 0.0
		Estado.PERSEGUINDO:
			_tempo_perseguindo += delta
			# sumiu da vista: o cardume DESISTE na hora, não fica mordendo
			# o ar. É o que dá valor ao fôlego gasto.
			if _alvo and not _percepcao.pode_ver(_alvo):
				estado = Estado.DESISTINDO
				_tempo = 0.0
				velocity = Vector2.ZERO
				move_and_slide()
				queue_redraw()
				return
			if _alvo:
				velocity = (_alvo.global_position - global_position).normalized() * velocidade
			_morder()
			if _tempo_perseguindo >= tempo_desespera:
				estado = Estado.DESISTINDO
				_tempo = 0.0
			elif _alvo and dist > raio_percepcao * 1.05 and _tempo_perseguindo > 0.8:
				# o jogador escapou de verdade: desiste na hora
				estado = Estado.DESISTINDO
				_tempo = 0.0
		Estado.DESISTINDO:
			# volta ao ninho e reconhece a derrota
			velocity = (centro - global_position).normalized() * velocidade * 0.8
			if global_position.distance_to(centro) < 16.0 or _tempo >= 1.6:
				estado = Estado.RONDA
				_angulo = 0.0
				_tempo = 0.0

	move_and_slide()
	queue_redraw()


func _morder() -> void:
	if _recarga > 0.0 or _alvo == null:
		return
	if not _percepcao.pode_ver(_alvo):
		return
	if global_position.distance_to(_alvo.global_position) > raio_mordida:
		return
	_recarga = 1.1
	var vitais := _alvo.get_node_or_null("Vitals")
	if vitais and vitais.has_method("forcar_dano"):
		vitais.forcar_dano(dano)
		vitais.ficar_invencivel(0.7)
	_flash = 0.22
	mordida.emit(dano)


# ------------------------------------------------------------------ desenho

func _draw() -> void:
	# água agitada embaixo do cardume
	var agit: float = 0.5 + 0.5 * sin(_tempo * 9.0)
	draw_circle(Vector2.ZERO, raio_mordida + 3.0,
			Color(AGUA, 0.28 + 0.12 * agit))

	var cor := Color("#2F4F52") if estado != Estado.PERSEGUINDO else Color("#3A5E5C")
	for i in _corpos.size():
		var base: Vector2 = _corpos[i]
		# cada piranha vibra um pouco, fora de fase
		var jitter: float = sin(_tempo * 12.0 + float(i) * 1.7) * 1.2
		var p: Vector2 = base + Vector2(0, jitter)
		var para: Vector2 = (Vector2.ZERO - p).normalized()
		var frente: Vector2 = p + para * 4.0
		# corpo
		draw_colored_polygon(PackedVector2Array([
			frente, p + Vector2(0, -3.2), p - para * 4.0, p + Vector2(0, 3.2)
		]), cor)
		# cauda
		draw_line(p - para * 4.0, p - para * 6.5, cor.darkened(0.25), 1.4, true)
		# dentes na frente (é o que faz ler como piranha)
		draw_line(frente + Vector2(-1, -1), frente + Vector2(-1, 1), MARFIM, 1.0, true)

	# olhos vermelhos quando está perseguindo
	if estado == Estado.PERSEGUINDO:
		for i in _corpos.size():
			var p: Vector2 = _corpos[i]
			var para: Vector2 = (Vector2.ZERO - p).normalized()
			draw_circle(p + para * 2.0 + Vector2(-1.5, 0), 1.0, CORAL)

	if _flash > 0.0:
		draw_arc(Vector2.ZERO, raio_mordida, 0, TAU, 20,
				Color(CORAL, _flash * 3.0), 2.0, true)


## Não é derrotável: receber mordida só agita o cardume.
func receber_dano(_q: int, _d: Vector2 = Vector2.ZERO) -> void:
	_flash = 0.2
	# atacar o cardume só o enfurece — reforça que a resposta é fugir
	if estado == Estado.RONDA:
		estado = Estado.PERSEGUINDO
		_tempo_perseguindo = 0.0
	queue_redraw()
