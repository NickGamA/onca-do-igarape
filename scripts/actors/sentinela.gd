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
signal morreu

enum Estado { PATRULHANDO, ALERTA, ATORDOADO, MORTO }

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

@export var vida_maxima: int = 5
var vida: int = 5
## Tempo atordoado após levar dano — é a janela de contra-ataque do jogador.
@export var tempo_atoroado: float = 0.45
## Empurrão do golpe, em pixels.
@export var empurrao_dano: float = 26.0

var _tempo_estado: float = 0.0
var _empurrao: Vector2 = Vector2.ZERO
var _piscar: float = 0.0

var _destino: Vector2
var _jogador: Node2D
var _direcao: Vector2 = Vector2.RIGHT

const VELOCIDADE_ALERTA := 1.7


func _ready() -> void:
	add_to_group("inimigo")
	vida = vida_maxima
	_destino = ponto_b
	# get_current_scene() devolve nulo quando a cena é instanciada por um nó
	# pai (scenes/root.tscn) ou por um script de teste. Era por isso que a
	# sentinela "parou de perseguir": ela nunca achava o jogador.
	_jogador = _achar_jogador()


func receber_dano(quantidade: int, direcao: Vector2 = Vector2.ZERO) -> void:
	if estado == Estado.MORTO:
		return
	vida = maxi(vida - quantidade, 0)
	_piscar = 0.18
	_empurrao = direcao.normalized() * empurrao_dano
	_tempo_estado = 0.0

	if vida <= 0:
		estado = Estado.MORTO
		velocity = Vector2.ZERO
		set_physics_process(false)
		_morrer()
		return

	estado = Estado.ATORDOADO
	queue_redraw()


func _morrer() -> void:
	morreu.emit()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.35)
	tween.tween_callback(queue_free)


## Sobe pela árvore procurando "Player" e, se não achar, usa o grupo.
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
	if _piscar > 0.0:
		_piscar = maxf(_piscar - delta, 0.0)
		queue_redraw()

	# Empurrão do dano decai rápido — dá impacto sem tirar o inimigo do lugar.
	if _empurrao.length() > 1.0:
		_empurrao = _empurrao.move_toward(Vector2.ZERO, 260.0 * delta)
		velocity = _empurrao
		move_and_slide()
		queue_redraw()
		return

	if estado == Estado.ATORDOADO:
		_tempo_estado += delta
		velocity = Vector2.ZERO
		if _tempo_estado >= tempo_atoroado:
			estado = Estado.ALERTA
			_tempo_estado = 0.0
			queue_redraw()
		return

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

	# Camuflagem: Luma está no cone, mas não está visível. A verificação vem
	# ANTES do teste de ângulo de propósito — quem está escondida não "quase
	# é vista", ela simplesmente não é vista.
	var camu: Node = _jogador.get_node_or_null("Camuflagem")
	if camu != null and camu.camuflada:
		jogador_visivel = false
		if estava:
			_ao_perder_jogador()
		return

	if para.length() <= alcance_visao:
		var ang := absf(para.normalized().angle_to(_direcao))
		jogador_visivel = ang <= abertura_visao * 0.5
	else:
		jogador_visivel = false

	if jogador_visivel and not estava:
		estado = Estado.ALERTA
		detectou_jogador.emit()


## Perder a pista não é voltar a patrulhar na hora: a sentinela fica um tempo
## no último lugar onde viu algo. Isso dá ao jogador a janela para se afastar
## em vez de a sentinela simplesmente "esquecer" no mesmo frame.
func _ao_perder_jogador() -> void:
	estado = Estado.ALERTA
	_destino = _jogador.global_position


func _draw() -> void:
	# Corpo provisório: silhueta escura com contorno, como pede a seção 3.3
	# ("todos os inimigos usam contornos externos escuros contrastantes").
	var corpo := PackedVector2Array([
		Vector2(0, -10), Vector2(7, -4), Vector2(6, 8),
		Vector2(-6, 8), Vector2(-7, -4),
	])
	var cor_corpo := Color("#2A1F1A")
	if _piscar > 0.0:
		cor_corpo = cor_corpo.lerp(Color("#F4E8C9"), clampf(_piscar / 0.18, 0.0, 1.0))
	draw_colored_polygon(corpo, cor_corpo)
	var fechado := corpo.duplicate()
	fechado.append(corpo[0])
	draw_polyline(fechado, Color("#F87863") if estado == Estado.ALERTA else Color("#7A5F47"), 1.5, true)

	# Olhos
	var olho_y := -3.0
	draw_circle(Vector2(-2.5, olho_y), 1.3, cor_cone.lightened(0.25))
	draw_circle(Vector2(2.5, olho_y), 1.3, cor_cone.lightened(0.25))

	# Barra de vida: só aparece depois do primeiro dano. Antes disso seria
	# ruído visual — o jogador ainda não tem motivo para se importar.
	if vida < vida_maxima and estado != Estado.MORTO:
		var largura := 16.0
		var fracao_s := float(vida) / float(maxi(vida_maxima, 1))
		draw_rect(Rect2(-largura * 0.5, -16, largura, 2.5), Color(0x10, 0x1D, 0x24, 0.75))
		draw_rect(Rect2(-largura * 0.5, -16, largura * fracao_s, 2.5), cor_cone)

	# Cone de visão em GRADIENTE, não em bloco chapado.
	# Antes era um polígono de opacidade única e virava um holofote de palco.
	# A solução: subdividir o cone em fatias e ir dissolvendo até ficar quase
	# nada na ponta. O jogador lê o alcance sem o cone competir com a cena.
	# Em alerta, o gradiente fica mais denso e mais quente — a mudança de
	# INTENSIDADE é o aviso, não uma cor berrante.
	var base := _direcao.angle()
	var segmentos := 14
	var fatias := 5
	var alfa_base := 0.115 if estado == Estado.ALERTA else 0.055
	var cor := cor_cone if estado == Estado.ALERTA else cor_cone.darkened(0.25)

	for f in fatias:
		var r0 := alcance_visao * float(f) / float(fatias)
		var r1 := alcance_visao * float(f + 1) / float(fatias)
		# Dissolve do centro para a ponta: a queda não é linear, senão ainda
		# aparece uma borda dura na última fatia.
		var queda := 1.0 - float(f) / float(fatias)
		var alfa := alfa_base * pow(queda, 1.6)
		var pts := PackedVector2Array()
		for i in segmentos + 1:
			var a := base - abertura_visao * 0.5 + abertura_visao * float(i) / float(segmentos)
			pts.append(Vector2(cos(a), sin(a)) * r0)
		for i in range(segmentos, -1, -1):
			var a := base - abertura_visao * 0.5 + abertura_visao * float(i) / float(segmentos)
			pts.append(Vector2(cos(a), sin(a)) * r1)
		draw_colored_polygon(pts, Color(cor, alfa))

	# Duas linhas-guia fracas nas bordas: dão a FORMA do alcance sem preencher.
	var borda := Color(cor, 0.16 if estado == Estado.ALERTA else 0.085)
	for sinal: float in [-1.0, 1.0]:
		var a: float = base + abertura_visao * 0.5 * sinal
		draw_line(Vector2(cos(a), sin(a)) * 10.0,
				Vector2(cos(a), sin(a)) * alcance_visao, borda, 1.0, true)
