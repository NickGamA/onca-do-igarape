extends CharacterBody2D
## Ariranha — fase 2 (E13)
##
## Ao contrário da capivara, a ariranha ATACA em grupo e é rápida na água.
## É o predador que faz a fase 2 ter perigo real sem precisar de chefe: a
## Sucuri é o obstáculo, a ariranha é o que te obriga a usar a esquiva
## recém-conquistada.
##
## Ela só é perigosa perto da água — em terra é lenta. Isso dá ao jogador
## uma leitura do mapa: a margem é segura, o córrego não é.

signal mordida(dano: int)

@export var vida_maxima: int = 5
@export var velocidade: float = 96.0
@export var raio_percepcao: float = 150.0
@export var raio_mordida: float = 26.0
@export var dano: int = 1

var vida: int = 5
var _alvo: Node2D
var _tempo: float = 0.0
var _recarga: float = 0.0
var _flash: float = 0.0
var _olhar: Vector2 = Vector2.RIGHT
var _percepcao = load("res://scripts/game/percepcao.gd")

const NOITE := Color("#101D24")
const CORAL := Color("#F87863")


func _ready() -> void:
	add_to_group("ariranha")
	add_to_group("inimigo")
	vida = vida_maxima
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
	if _alvo == null:
		_alvo = _achar_jogador()

	# CAMUFLAGEM: sem ver, volta a patrulhar em vez de caçar.
	var ve: bool = _alvo != null and _percepcao.pode_ver(_alvo)
	if _alvo and ve and global_position.distance_to(_alvo.global_position) <= raio_percepcao:
		var dir: Vector2 = (_alvo.global_position - global_position).normalized()
		_olhar = dir
		velocity = dir * velocidade
		if global_position.distance_to(_alvo.global_position) <= raio_mordida:
			_morder()
	else:
		# patrulha curta em volta do próprio ponto
		var a: float = _tempo * 1.1
		velocity = Vector2(cos(a), sin(a * 0.8)) * 28.0
		if velocity.length() > 1.0:
			_olhar = velocity.normalized()

	move_and_slide()
	queue_redraw()


func _morder() -> void:
	if _recarga > 0.0 or _alvo == null:
		return
	if not _percepcao.pode_ver(_alvo):
		return
	_recarga = 1.3
	var vitais := _alvo.get_node_or_null("Vitals")
	if vitais and vitais.has_method("forcar_dano"):
		vitais.forcar_dano(dano)
		vitais.ficar_invencivel(0.6)
	mordida.emit(dano)


func receber_dano(q: int, _d: Vector2 = Vector2.ZERO) -> void:
	vida -= q
	_flash = 0.18
	if vida <= 0:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var corpo := Color("#4A3B2E") if _flash <= 0.0 else Color("#F4E8C9")
	# corpo alongado, cauda longa
	draw_line(Vector2.ZERO, -_olhar * 20.0, corpo, 7.0, true)
	draw_line(-_olhar * 20.0, -_olhar * 30.0, corpo.darkened(0.2), 4.0, true)
	# tronco
	draw_line(-_olhar * 8.0, _olhar * 8.0, corpo, 11.0, true)
	# cabeça
	draw_circle(_olhar * 11.0, 6.0, corpo)
	# focinho
	draw_circle(_olhar * 16.0, 3.0, corpo.darkened(0.15))
	# peito claro (a marca da ariranha)
	draw_circle(_olhar * 13.0 + Vector2(0, 4), 3.0, Color("#C9BFA6"))
	# olhos
	draw_circle(_olhar * 12.0 + _olhar.orthogonal() * 2.5, 1.3, NOITE)
	draw_circle(_olhar * 12.0 - _olhar.orthogonal() * 2.5, 1.3, NOITE)
	# patas
	for s in [-1.0, 1.0]:
		var base: Vector2 = _olhar * 4.0 + _olhar.orthogonal() * (s * 6.0)
		draw_line(base, base + Vector2(0, 5), corpo.darkened(0.3), 2.5, true)
