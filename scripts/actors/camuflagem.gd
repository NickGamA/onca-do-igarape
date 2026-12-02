extends Node2D
## Camuflagem de Luma (E06)
##
## A habilidade que fecha o ciclo furtivo do TDE1: Luma desaparece da vista da
## sentinela enquanto o fôlego aguenta.
##
## A regra que faz isso ser uma decisão e não um botão de invencibilidade:
## a camuflagem NÃO é grátis e NÃO é infinita. Ela drena fôlego continuamente,
## então o tempo que você passa escondida é tempo que você não tem para
## esquivar. Ficar invisível é uma escolha sobre onde gastar o recurso.
##
## E há uma segunda regra, mais importante que a primeira: ATACAR REVELA.
## Se você pudesse atacar camuflada, a camuflagem substituiria o combate em vez
## de complementá-lo. O jogador nunca mais sairia do estado escondido.

signal camuflagem_ativada
signal camuflagem_desativada
signal camuflagem_interrompida  # acabou o fôlego no meio
signal camuflagem_negada        # tentou fora da vegetação alta

## Fôlego drenado por segundo enquanto camuflada.
@export var drenagem: float = 17.0
## Fôlego mínimo para conseguir ENTRAR na camuflagem.
@export var folego_minimo: float = 14.0
## Opacidade do sprite quando camuflada. Não é 0 de propósito: o jogador
## precisa se ver para não se perder na tela. 0,16 é "quase invisível para o
## inimigo, ainda visível para quem joga".
@export var alfa_camuflado: float = 0.16
## Tempo para entrar e sair (dá a sensação de "dissolver", não de piscar).
@export var tempo_transicao: float = 0.22

var camuflada: bool = false
## 0 = visível, 1 = totalmente camuflada. Anima a transição.
var visibilidade: float = 0.0

## Verdadeiro quando Luma está dentro de uma zona de vegetação alta.
var em_vegetacao: bool = false
## Quanto tempo a tentativa de camuflar fora da vegetação foi negada.
## O HUD e o desenho usam isso para dar o retorno visual.
var negativa: float = 0.0

var _alvo_visibilidade: float = 0.0
var _pulso: float = 0.0

const GRUPO_VEGETACAO := "vegetacao_alta"
const DURACAO_NEGATIVA := 0.55

@onready var _player: CharacterBody2D = get_parent()
@onready var _sprite: AnimatedSprite2D = get_parent().get_node_or_null("AnimatedSprite2D")
@onready var _vitais: Node = get_parent().get_node_or_null("Vitals")


func _physics_process(delta: float) -> void:
	if _player == null:
		return

	# O combate tem prioridade sobre a camuflagem: se o jogador está no meio
	# de um golpe, apertar camuflagem não faz nada. Isso evita o exploit de
	# "esconder durante a recuperação do ataque".
	var combate: Node = _player.get_node_or_null("Combate")
	var ocupado: bool = combate != null and combate.ocupado

	_atualizar_vegetacao()

	if Input.is_action_just_pressed("toggle_camouflage") and not ocupado:
		if camuflada:
			desativar()
		elif em_vegetacao:
			ativar()
		else:
			_negar()

	# Sair da vegetação desfaz a camuflagem na hora. Não é punição: é
	# coerência — ela não tem onde se esconder no descampado.
	if camuflada and not em_vegetacao:
		desativar()

	if camuflada:
		if _vitais == null:
			return
		# Drena continuamente. Se o fôlego acabar, cai sozinha — e o jogador
		# sente isso como "acabou o ar", não como um bug.
		# Drenagem contínua: usa drenar_folego() para não deixar a
		# recuperação travada. O mínimo de 0,5 é o que dispara o fim.
		if _vitais.has_method("drenar_folego"):
			_vitais.drenar_folego(drenagem, delta, 0.5)
		else:
			_vitais.gastar_folego(drenagem * delta)
		if _vitais.folego <= 0.5:
			# fôlego acabou: sai da camuflagem e libera a recuperação
			desativar(true)
			return

	if negativa > 0.0:
		negativa = maxf(negativa - delta, 0.0)
		queue_redraw()

	_atualizar_visibilidade(delta)


func _atualizar_vegetacao() -> void:
	em_vegetacao = false
	for zona in get_tree().get_nodes_in_group(GRUPO_VEGETACAO):
		if zona.has_method("contem") and zona.contem(_player):
			em_vegetacao = true
			return


func _negar() -> void:
	negativa = DURACAO_NEGATIVA
	camuflagem_negada.emit()
	queue_redraw()


func ativar() -> void:
	if camuflada:
		return
	# A vegetação é pré-requisito. Checar aqui também (e não só na entrada)
	# protege quem chamar ativar() por código, como os testes.
	if not em_vegetacao:
		_negar()
		return
	if _vitais and _vitais.folego < folego_minimo:
		return
	camuflada = true
	_alvo_visibilidade = 1.0
	if _vitais and _vitais.has_method("bloquear_recuperacao"):
		_vitais.bloquear_recuperacao()
	camuflagem_ativada.emit()


func desativar(por_falta_de_folego: bool = false) -> void:
	if not camuflada:
		return
	camuflada = false
	_alvo_visibilidade = 0.0
	if _vitais and _vitais.has_method("liberar_recuperacao"):
		_vitais.liberar_recuperacao()
	if por_falta_de_folego:
		camuflagem_interrompida.emit()
	else:
		camuflagem_desativada.emit()


## Chamado pelo Combate: atacar ou esquivar revela Luma na hora.
func revelar() -> void:
	if camuflada:
		desativar()


func _atualizar_visibilidade(delta: float) -> void:
	if is_equal_approx(visibilidade, _alvo_visibilidade):
		if camuflada:
			_pulso += delta
			queue_redraw()   # mantém a ondulação viva
		return

	visibilidade = move_toward(visibilidade, _alvo_visibilidade,
			delta / maxf(tempo_transicao, 0.01))

	if _sprite:
		_sprite.modulate.a = lerpf(1.0, alfa_camuflado, visibilidade)
	queue_redraw()


func _draw() -> void:
	# Retorno da tentativa negada: um X coral que se apaga. Sem isso, apertar
	# o botão fora da vegetação parece um bug em vez de uma regra.
	if negativa > 0.0:
		var a := negativa / DURACAO_NEGATIVA
		var d := 7.0 + (1.0 - a) * 5.0
		var cor_n := Color("#F87863")
		draw_line(Vector2(-d, -d - 8), Vector2(d, d - 8), Color(cor_n, 0.85 * a), 2.0, true)
		draw_line(Vector2(d, -d - 8), Vector2(-d, d - 8), Color(cor_n, 0.85 * a), 2.0, true)

	if visibilidade <= 0.01:
		return
	# Contorno ondulado: é o que diz "você está camuflada" sem entregar a
	# posição exata. Some quando a transição termina de reverter.
	var raio := 16.0 + sin(_pulso * 6.0) * 1.5
	var alfa := 0.30 * visibilidade
	var cor := Color("#63B39A")
	var seg := 28
	for i in seg:
		var a0 := TAU * float(i) / float(seg) + _pulso * 0.8
		var a1 := TAU * float(i + 1) / float(seg) + _pulso * 0.8
		var r0 := raio + sin(_pulso * 4.0 + float(i)) * 1.2
		var r1 := raio + sin(_pulso * 4.0 + float(i + 1)) * 1.2
		draw_line(Vector2(cos(a0), sin(a0) - 0.35) * r0 * Vector2(1.0, 0.75),
				Vector2(cos(a1), sin(a1) - 0.35) * r1 * Vector2(1.0, 0.75),
				Color(cor, alfa), 1.0, true)
