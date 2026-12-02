extends Node
## Natação de Luma (E07)
##
## A água deixa de ser parede e passa a ser passagem. Luma nada, mas nadar
## custa: a velocidade cai, o fôlego drena enquanto o corpo está submerso, e
## sair da água devolve os dois.
##
## Por que o fôlego aqui não é castigo: a E06 já ensinou que esconder-se custa
## fôlego. Na E07 o jogador descobre que ATRAVESSAR o cenário custa o mesmo
## recurso. Isso transforma o fôlego no eixo do jogo — a barra verde-folha do
## HUD passa a ser consultada o tempo todo, que é o que o TDE1 pede na 3.4.
##
## Regra de sobrevivência: fôlego zerado na água não mata. Luma é uma onça,
## ela nada por instinto; o que acontece é que a camuflagem e a esquiva ficam
## impraticáveis até a barra voltar. Punir com morte seria punir exploração.

signal entrou_na_agua
signal saiu_da_agua
signal folego_critico

enum Meio { TERRA, AGUA_RASA, AGUA_PROFUNDA }

## Velocidade máxima em cada meio. A água profunda é 55% da terra: incentiva
## atravessar pelo raso quando existe caminho, mas não bloqueia.
const VELOCIDADE := {
	Meio.TERRA: 1.0,
	# Reduzido na revisão da Helen: 0,78 e 0,55 pareciam "quase terra".
	# Uma onça nadando vai a menos da metade do ritmo de caminhada.
	Meio.AGUA_RASA: 0.62,
	Meio.AGUA_PROFUNDA: 0.40,
}

## Fôlego drenado por segundo em cada meio aquático.
const DRENAGEM := {
	Meio.TERRA: 0.0,
	Meio.AGUA_RASA: 4.5,
	Meio.AGUA_PROFUNDA: 11.0,
}

## Abaixo disto, a natação fica pesada e o HUD avisa. Não impede o movimento.
const FOLEGO_CRITICO := 15.0

var meio: Meio = Meio.TERRA
var submerso: bool = false

var _meio_anterior: Meio = Meio.TERRA
var _critico_emitido: bool = false
var _tempo_na_agua: float = 0.0

@onready var _player: CharacterBody2D = get_parent()
@onready var _vitais: Node = get_parent().get_node_or_null("Vitals")
@onready var _nivel: Node = get_parent().get_parent().get_node_or_null("Nivel")


func _physics_process(delta: float) -> void:
	if _player == null:
		return

	var novo_meio := _meio_na_posicao()
	if novo_meio != _meio_anterior:
		_ao_mudar_meio(_meio_anterior, novo_meio)
		_meio_anterior = novo_meio
	meio = novo_meio
	submerso = meio != Meio.TERRA

	if submerso:
		_tempo_na_agua += delta
		_drenar_folego(delta)
	else:
		_tempo_na_agua = 0.0
		_critico_emitido = false


## Pergunta ao gerador do nível em que tile Luma está.
##
## Por que perguntar, e não usar Area2D: o nível já sabe onde está a água — é
## o mapa de texto. Uma Area2D por tile de água seriam centenas de nós para
## responder o que uma consulta em um dicionário responde. Area2D entra quando
## a forma da água não for regular; aqui ela é.
func _meio_na_posicao() -> Meio:
	if _nivel == null or not _nivel.has_method("meio_em"):
		return Meio.TERRA
	return _nivel.meio_em(_player.global_position)


## Fator de velocidade para o Player consultar em luma.gd.
func fator_velocidade() -> float:
	return float(VELOCIDADE.get(meio, 1.0))


func _drenar_folego(delta: float) -> void:
	if _vitais == null:
		return

	var taxa: float = DRENAGEM.get(meio, 0.0)
	if taxa <= 0.0:
		return

	# drenar_folego(), não gastar_folego(): a versão contínua abre a pausa de
	# recuperação sem travar o estado. Era gastar_folego() aqui que deixava a
	# barra parada depois de sair da água.
	_vitais.drenar_folego(taxa, delta)
	if _vitais.folego <= 0.5 and not _critico_emitido:
		_critico_emitido = true
		folego_critico.emit()

	if _vitais.folego <= FOLEGO_CRITICO and not _critico_emitido:
		_critico_emitido = true
		folego_critico.emit()


func _ao_mudar_meio(de: Meio, para: Meio) -> void:
	if de == Meio.TERRA and para != Meio.TERRA:
		entrou_na_agua.emit()
	elif de != Meio.TERRA and para == Meio.TERRA:
		saiu_da_agua.emit()


## Quanto tempo Luma já está submersa — o painel de depuração usa.
func tempo_submersa() -> float:
	return _tempo_na_agua
