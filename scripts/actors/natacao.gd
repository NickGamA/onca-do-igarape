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

signal agua_bloqueada    # tentou entrar na água sem a habilidade de nado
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
## Verdadeiro quando a água está recusando a entrada por falta de nado.
## O HUD usa para o aviso, e o Player usa para parar na margem.
var bloqueada_pela_habilidade: bool = false
## Último ponto em terra firme. É para cá que a barreira devolve o corpo.
var _ultima_segura: Vector2 = Vector2.ZERO
var _aviso: float = 0.0
var _critico_emitido: bool = false
var _tempo_na_agua: float = 0.0

@onready var _player: CharacterBody2D = get_parent()
@onready var _vitais: Node = get_parent().get_node_or_null("Vitals")
## O nó do mundo. Procura SUBINDO a árvore em vez de fixar um caminho: o
## "Mundo" já morou em dois lugares (filho do Main e, antes, "Nivel") e com
## caminho fixo esta variável ficava null — o que silenciosamente desligava
## a natação inteira: sem meio, sem drenagem, sem velocidade reduzida.
@onready var _nivel: Node = _achar_mundo()


func _achar_mundo() -> Node:
	var atual: Node = get_parent()
	while atual != null:
		var m := atual.get_node_or_null("Mundo")
		if m != null:
			return m
		atual = atual.get_parent()
	return null


## A progressão mora num autoload que não existe em teste `-s`. Ver
## scripts/game/prog.gd para o porquê. Aqui só o atalho.
func _p() -> Node:
	return get_tree().root.get_node_or_null("Progressao")

func _physics_process(delta: float) -> void:
	if _player == null:
		return

	var novo_meio := _meio_na_posicao()

	# REGRA DE PROGRESSÃO: sem a habilidade de nado, a água é parede.
	# A recusa acontece aqui, e não no mapa, porque a água continua sendo
	# visível e molhada: o jogador vê o caminho e não pode usá-lo. É essa
	# diferença que faz a habilidade ser desejada, em vez de o caminho
	# simplesmente não existir.
	if novo_meio != Meio.TERRA and not _p().tem("nado"):
		bloqueada_pela_habilidade = true
		# Empurra de volta para a última posição em terra. Sem isto o corpo
		# entrava no tile d'água e só então era classificado como terra: a
		# barreira existia no estado, não no mundo, e dava para atravessar
		# a natação inteira "andando".
		if _ultima_segura != Vector2.ZERO:
			_player.global_position = _ultima_segura
			_player.velocity = Vector2.ZERO
		_aviso = maxf(_aviso - delta, 0.0)
		if _aviso <= 0.0:
			_aviso = 1.2
			agua_bloqueada.emit()
		meio = Meio.TERRA
		return
	bloqueada_pela_habilidade = false
	if novo_meio == Meio.TERRA:
		_ultima_segura = _player.global_position

	if novo_meio != _meio_anterior:
		_ao_mudar_meio(_meio_anterior, novo_meio)
		_meio_anterior = novo_meio
	meio = novo_meio
	submerso = meio != Meio.TERRA

	# A contenção nos limites saiu daqui: ela era feita só pela natação, e
	# só quando esta achava o nó do mundo — ou seja, não existia na maior
	# parte do tempo. Ficou no Player (luma.gd), que vale em todo caminho.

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
