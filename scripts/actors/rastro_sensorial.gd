extends Node2D
## Rastro Sensorial — o sentido de Luma (E04)
##
## Mecânica de assinatura do TDE1: parar por 2 segundos revela pegadas, marcas
## de garra e carcaças que estão invisíveis durante o movimento.
##
## Por que isso funciona como mecânica e não como enfeite: obriga o jogador a
## PARAR num jogo de ação. O ritmo do jogo passa a alternar entre paciência e
## explosão — que é exatamente o "core loop" descrito na seção 5 do TDE1.
##
## Implementação: o sistema não sabe onde estão os rastros. Ele pede ao grupo
## "rastro" que se revele. Na E04 existe um grupo pequeno; na E07 serão dezenas.

signal rastro_ativado
signal rastro_desativado

## Tempo parado necessário para o sentido ativar (TDE1, seção 2).
@export var tempo_para_ativar: float = 2.0
## Velocidade abaixo da qual Luma conta como parada (px/s).
@export var limite_movimento: float = 6.0
## Raio em que os rastros são percebidos.
@export var raio_percepcao: float = 190.0

var ativo: bool = false

var _tempo_parado: float = 0.0
var _alvo: Node2D

@onready var _hud_aviso: CanvasLayer


func _ready() -> void:
	# O RastroSensorial é filho do Player: o alvo é o próprio pai.
	if get_parent() is CharacterBody2D:
		_alvo = get_parent()
	else:
		push_warning("RastroSensorial: precisa ser filho do Player")


func _process(delta: float) -> void:
	if _alvo == null:
		return

	var parado: bool = _alvo.velocity.length() < limite_movimento

	if parado:
		_tempo_parado += delta
	else:
		_tempo_parado = 0.0

	var deveria_ativar := _tempo_parado >= tempo_para_ativar

	if deveria_ativar != ativo:
		ativo = deveria_ativar
		if ativo:
			rastro_ativado.emit()
		else:
			rastro_desativado.emit()
		_aplicar_nos_rastros()


## Revela ou esconde todos os rastros dentro do raio de percepção.
func _aplicar_nos_rastros() -> void:
	for no in get_tree().get_nodes_in_group("rastro"):
		if no is Node2D and "revelado" in no:
			var perto: bool = no.global_position.distance_to(_alvo.global_position) <= raio_percepcao
			no.definir_revelado(ativo and perto)


## Progresso de 0 a 1 até a ativação — o HUD usa isso para o anel de espera.
func progresso() -> float:
	return clampf(_tempo_parado / maxf(tempo_para_ativar, 0.01), 0.0, 1.0)
