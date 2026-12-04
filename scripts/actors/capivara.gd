extends CharacterBody2D
## Capivara — fase 2 (E13)
##
## Anda em GRUPO e é arisca, não agressiva: quando Luma se aproxima, o bando
## inteiro corre na direção oposta. É o oposto do cardume da fase 1 — e é
## essa inversão que ensina algo novo. Na fase 1 o perigo persegue; aqui o
## animal foge e o que atrapalha é o CORPO dele no caminho.
##
## Por que ela é derrotável mas não vale a pena: tem vida, mas morder uma
## capivara não dá nada. O jogador descobre que violência sem recompensa é
## ruído — e para de testar a mordida em tudo que se move.

signal fugiu

@export var vida_maxima: int = 3
@export var velocidade_fuga: float = 105.0
@export var raio_medo: float = 78.0
@export var rebanho: String = ""

var vida: int = 3
var fugindo: bool = false
var _alvo: Node2D
var _tempo: float = 0.0
var _flash: float = 0.0
var _destino: Vector2 = Vector2.ZERO
var _olhar: Vector2 = Vector2.RIGHT
var _percepcao = load("res://scripts/game/percepcao.gd")

const NOITE := Color("#101D24")
const MARFIM := Color("#F4E8C9")
const FOLHA := Color("#63B39A")

func _ready() -> void:
	add_to_group("capivara")
	if rebanho != "":
		add_to_group("rebanho_" + rebanho)
	vida = vida_maxima
	_alvo = _achar_jogador()
	_destino = global_position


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
	_flash = maxf(_flash - delta, 0.0)
	if _alvo == null:
		_alvo = _achar_jogador()

	if _alvo and _percepcao.pode_ver(_alvo):
		var d: float = global_position.distance_to(_alvo.global_position)
		if d <= raio_medo and not fugindo:
			fugindo = true
			fugiu.emit()
		elif fugindo and d > raio_medo * 1.5:
			fugindo = false

	if fugindo and _alvo:
		# corre para longe do jogador, com o bando inteiro mudando junto
		var para_longe: Vector2 = (global_position - _alvo.global_position).normalized()
		_olhar = para_longe
		velocity = para_longe * velocidade_fuga
	else:
		# pasta devagar em volta do ponto de origem
		_tempo += delta * 0.2
		var p: Vector2 = _destino + Vector2(cos(_tempo) * 24.0, sin(_tempo * 0.7) * 10.0)
		var dir: Vector2 = (p - global_position)
		if dir.length() > 2.0:
			_olhar = dir.normalized()
			velocity = dir.normalized() * 22.0
		else:
			velocity = Vector2.ZERO

	move_and_slide()
	queue_redraw()


func receber_dano(q: int, _d: Vector2 = Vector2.ZERO) -> void:
	# Morder capivara não é recompensado: ela só foge mais rápido.
	vida -= q
	_flash = 0.2
	fugindo = true
	velocidade_fuga = 140.0
	queue_redraw()


func _draw() -> void:
	var corpo := Color("#8A7A5C") if _flash <= 0.0 else Color("#F4E8C9")
	var esc := Color("#6B5D45")
	# tronco arredondado, focinho quadrado, patas curtas
	draw_ellipse_aprox(Vector2.ZERO, 15.0, 10.0, corpo)
	draw_ellipse_aprox(_olhar * 13.0, 8.0, 7.0, corpo)
	# orelhas pequenas
	draw_circle(_olhar * 11.0 + Vector2(0, -7), 2.2, esc)
	# olho
	draw_circle(_olhar * 15.0 + Vector2(0, -2), 1.6, NOITE)
	# focinho escuro
	draw_circle(_olhar * 19.0, 2.4, esc)
	# patas
	for s in [-1.0, 1.0]:
		draw_line(Vector2(0, 8) + Vector2(s * 6, 0), Vector2(0, 13) + Vector2(s * 6, 0),
				esc, 3.0, true)


## Elipse por linha grossa: draw_circle não tem eixo.
func draw_ellipse_aprox(c: Vector2, raio_x: float, raio_y: float, cor: Color) -> void:
	for i in 10:
		var a: float = TAU * float(i) / 10.0
		draw_circle(c + Vector2(cos(a) * raio_x * 0.72, sin(a) * raio_y * 0.72), raio_y * 0.62, cor)
