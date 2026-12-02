extends CharacterBody2D
## Sentinela — inimigo patrulhador (E04)
##
## Primeiro inimigo do jogo. Comportamento mínimo e legível, de propósito:
## patrulha entre dois pontos, tem cone de visão e reage ao detectar.
##
## Por que um cone visível: no TDE1 a mecânica central é ler o campo de visão
## do inimigo antes de agir. Se o cone não é visível, o jogador está adivinhando.
## O cone aqui é desenhado, não é Area2D — mais barato e suficiente na E04.

signal detectou_jogador

enum Estado { PATRULHANDO, ALERTA }

@export var velocidade: float = 34.0
@export var ponto_a: Vector2 = Vector2(0, 0)
@export var ponto_b: Vector2 = Vector2(160, 0)
## Alcance do cone, em pixels.
@export var alcance_visao: float = 96.0
## Abertura total do cone, em radianos (~60 graus).
@export var abertura_visao: float = 1.05
@export var cor_cone: Color = Color("#F87863")

var estado: Estado = Estado.PATRULHANDO
var jogador_visivel: bool = false

var _destino: Vector2
var _jogador: Node2D
var _direcao: Vector2 = Vector2.RIGHT

const VELOCIDADE_ALERTA := 1.7


func _ready() -> void:
	add_to_group("inimigo")
	_destino = ponto_b
	_jogador = get_tree().get_current_scene().get_node_or_null("Player") if get_tree().get_current_scene() else null


func _physics_process(delta: float) -> void:
	_atualizar_visao()

	if estado == Estado.ALERTA and jogador_visivel and _jogador:
		# persegue o jogador quando está dentro do cone
		var para_jogador := (_jogador.global_position - global_position).normalized()
		velocity = para_jogador * velocidade * VELOCIDADE_ALERTA
		_direcao = para_jogador
	else:
		estado = Estado.PATRULHANDO
		var para_destino := (_destino - global_position)
		if para_destino.length() < 6.0:
			_destino = ponto_a if _destino == ponto_b else ponto_b
			para_destino = (_destino - global_position)
		_direcao = para_destino.normalized()
		velocity = _direcao * velocidade

	move_and_slide()
	queue_redraw()


func _atualizar_visao() -> void:
	if _jogador == null:
		return
	var para := _jogador.global_position - global_position
	var estava := jogador_visivel

	if para.length() <= alcance_visao:
		var ang := absf(para.normalized().angle_to(_direcao))
		jogador_visivel = ang <= abertura_visao * 0.5
	else:
		jogador_visivel = false

	if jogador_visivel and not estava:
		estado = Estado.ALERTA
		detectou_jogador.emit()


func _draw() -> void:
	# Corpo provisório: silhueta escura com contorno, como pede a seção 3.3
	# ("todos os inimigos usam contornos externos escuros contrastantes").
	var corpo := PackedVector2Array([
		Vector2(0, -10), Vector2(7, -4), Vector2(6, 8),
		Vector2(-6, 8), Vector2(-7, -4),
	])
	draw_colored_polygon(corpo, Color("#2A1F1A"))
	var fechado := corpo.duplicate()
	fechado.append(corpo[0])
	draw_polyline(fechado, Color("#F87863") if estado == Estado.ALERTA else Color("#7A5F47"), 1.5, true)

	# Olhos
	var olho_y := -3.0
	draw_circle(Vector2(-2.5, olho_y), 1.3, cor_cone.lightened(0.25))
	draw_circle(Vector2(2.5, olho_y), 1.3, cor_cone.lightened(0.25))

	# Cone de visão: desenhado por cima, translúcido.
	var cor := Color(cor_cone, 0.16 if estado == Estado.ALERTA else 0.09)
	var base := _direcao.angle()
	var pts := PackedVector2Array([Vector2.ZERO])
	var segmentos := 12
	for i in segmentos + 1:
		var a := base - abertura_visao * 0.5 + abertura_visao * float(i) / float(segmentos)
		pts.append(Vector2(cos(a), sin(a)) * alcance_visao)
	draw_colored_polygon(pts, cor)
