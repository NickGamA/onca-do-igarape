extends CharacterBody2D
## Luma — movimentação (E01)
##
## Responsabilidade única desta etapa: andar em 8 direções, escolher a animação
## pela direção e manter a ordem de profundidade (y-sort) correta.
## Combate, camuflagem e fôlego entram nas etapas E05 e E06.
##
## Decisão de design: a colisão tem 24x18 e o sprite tem 48x48, como definido no
## TDE1 (seção 3.3). Por isso o sprite fica deslocado para cima em relação ao
## centro da colisão — os pés é que pisam no chão, não o meio da imagem.

@export var velocidade: float = 92.0
## Quanto tempo o sprite leva para virar o lado visualmente. 0 = instantâneo.
@export var aceleracao: float = 900.0
@export var desaceleracao: float = 1100.0

const DIRECOES := {
	"south": Vector2.DOWN,
	"north": Vector2.UP,
	"east": Vector2.RIGHT,
	"west": Vector2.LEFT,
}

var _ultima_direcao: String = "south"

## Direção para onde Luma olha, em vetor. O combate usa isso para saber
## para onde o golpe vai — se lesse o input, o golpe iria para a diagonál.
var direcao_olhar: Vector2 = Vector2.DOWN

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _combate: Node2D = $Combate
@onready var _natacao: Node = $Natacao

## Quando presa pela Sucuri, o movimento é travado e a esquiva vira tentativa
## de escapar. O sinal vem do chefe; o Player não conhece a classe do chefe.
var presa: bool = false
var _chefe_presa: Node = null

## Segundos em que o combate ignora o input. Usado ao entrar no jogo: sem
## isso, o mesmo toque que confirmou o menu dispara a esquiva no primeiro frame.
var trava_input: float = 0.0


func _ready() -> void:
	# O y-sort usa a posição Y do nó para decidir quem desenha na frente.
	# Isso faz a onça passar por trás da árvore quando está acima dela.
	y_sort_enabled = true
	add_to_group("player")
	_conectar_chefe()
	_animar("idle", _ultima_direcao)


## Escuta o chefe para saber quando está presa. Tolerante: se não houver
## chefe na cena, não faz nada.
func _conectar_chefe() -> void:
	var chefe: Node = null
	var lista := get_tree().get_nodes_in_group("chefe")
	if not lista.is_empty():
		chefe = lista[0]
	else:
		var p := get_parent()
		if p:
			chefe = p.get_node_or_null("Sucuri")
	if chefe == null:
		return

	_chefe_presa = chefe
	if chefe.has_signal("capturou_jogador"):
		chefe.capturou_jogador.connect(func(): presa = true)
	if chefe.has_signal("jogador_escapou"):
		chefe.jogador_escapou.connect(func(): presa = false)


func _physics_process(delta: float) -> void:
	# Presa: não anda, não ataca — só pode tentar escapar com a esquiva.
	if presa:
		velocity = Vector2.ZERO
		_animar("idle", _ultima_direcao)
		if Input.is_action_just_pressed("dodge_roll") and _chefe_presa:
			_chefe_presa.tentar_escapar()
		return

	# Durante um ataque ou esquiva, quem manda no movimento é o Combate.
	# Sem isso, o jogador poderia andar livremente enquanto golpeia — e o
	# "avanço" do golpe, que é o que dá peso ao ataque, seria anulado.
	if trava_input > 0.0:
		trava_input = maxf(trava_input - delta, 0.0)
		velocity = velocity.move_toward(Vector2.ZERO, desaceleracao * delta)
		_animar("idle", _ultima_direcao)
		move_and_slide()
		conter_no_mapa()
		return

	if _combate and _combate.ocupado:
		# O Combate (prioridade -10) já escreveu velocity e já chamou
		# move_and_slide neste frame. Luma se retira por completo: quando os
		# dois mexiam, cada ação corria em dobro.
		_animar("idle", _ultima_direcao)
		return

	var entrada := Vector2(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_up", "move_down")
	)

	if entrada.length_squared() > 1.0:
		entrada = entrada.normalized()

	# A velocidade depende do meio: nadar em água profunda é 55% do ritmo em
	# terra. Sem isso, a água seria só uma troca de cor no chão.
	var fator := 1.0
	if _natacao != null:
		fator = _natacao.fator_velocidade()
	var alvo := entrada * velocidade * fator

	if entrada.length_squared() > 0.0:
		velocity = velocity.move_toward(alvo, aceleracao * delta)
		_ultima_direcao = _direcao_de(entrada)
		direcao_olhar = entrada.normalized()
		_animar("walk", _ultima_direcao)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, desaceleracao * delta)
		_animar("idle", _ultima_direcao)

	move_and_slide()
	conter_no_mapa()


## Mantém o corpo dentro do mapa.
##
## Por que no Player e não no mapa: a contenção precisa valer em TODO caminho
## de movimento — andar, atacar (o Combate move o corpo), esquiva, empurrão de
## dano. Feita no mapa, cada um desses precisaria lembrar de chamá-la, e é
## exatamente assim que o bug aparece: era só a natação que chamava, e só
## quando ela achava o nó do mundo.
##
## Margem de 10 px: o sprite tem 48x48 mas a colisão fica baixa nos pés; 10 px
## impede que a colisão encoste na borda do mundo e serve para os dois.
func conter_no_mapa() -> void:
	var m := _achar_mundo()
	if m == null or not m.has_method("limitar"):
		return
	global_position = m.limitar(global_position)


func _achar_mundo() -> Node:
	var atual: Node = get_parent()
	while atual != null:
		var m := atual.get_node_or_null("Mundo")
		if m != null:
			return m
		atual = atual.get_parent()
	return null


func _direcao_de(entrada: Vector2) -> String:
	# Prioriza o eixo de maior intensidade para não piscar entre animações
	# quando o jogador anda na diagonal.
	if absf(entrada.x) > absf(entrada.y):
		return "east" if entrada.x > 0.0 else "west"
	return "south" if entrada.y > 0.0 else "north"


func _animar(estado: String, direcao: String) -> void:
	var nome := "%s_%s" % [estado, direcao]
	if _sprite.animation != nome:
		_sprite.play(nome)
