extends Node
## Progressão de Luma: fases e habilidades (E13)
##
## É o estado que atravessa o jogo inteiro, então vive em um nó só, autoload,
## e não dentro de um nível. Um nível é efêmero (recarrega na derrota, troca
## na passagem de fase); a progressão não pode ser, senão o jogador perde o
## nado ao morrer — que é o oposto de progressão.
##
## Duas listas mandam no jogo:
##   FASE_ATUAL  escolhe qual nível é montado
##   HABILIDADES decide o que Luma pode FAZER
##
## A regra que faz a progressão ser sentida: uma habilidade bloqueada não é
## "um botão que não responde", é uma PAREDE do mundo. Sem nado, a água funda
## recusa a entrada com um aviso; sem esquiva, o botão responde "ainda não".
## O jogador encontra o limite físico antes de ler que existe uma habilidade.

signal habilidade_desbloqueada(id: String, nome: String)
signal fase_alterada(numero: int)

const FASE_1 := 1
const FASE_2 := 2
const FASE_3 := 3
const TOTAL_FASES := 3

## Ordem de desbloqueio. `nivel_painel` é o índice no painel de habilidades
## (seção 4.4 do TDE1), que é a tela que mostra o que já foi conquistado.
const HABILIDADES := {
	"faro": {
		"nome": "Faro",
		"nivel_painel": 0,
		"desbloqueada_desde": FASE_1,
		"desc": "Parar 2 s revela pegadas, marcas e passagens escondidas.",
	},
	"nado": {
		"nome": "Nado",
		"nivel_painel": 2,
		"desbloqueada_desde": FASE_1,   # conquistada na fase 1
		"desc": "Atravessa a água. Sem ela, a água funda barra o caminho.",
	},
	"camuflagem": {
		"nome": "Camuflagem",
		"nivel_painel": 1,
		"desbloqueada_desde": FASE_2,
		"desc": "Translúcida dentro da vegetação alta. Atacar revela.",
	},
	"esquiva": {
		"nome": "Esquiva",
		"nivel_painel": 3,
		"desbloqueada_desde": FASE_2,   # conquistada na fase 2
		"desc": "Impulso lateral com invencibilidade curta. Custa fôlego.",
	},
}

var fase_atual: int = FASE_1

## Estado de cada habilidade. `faro` começa ligada porque é o sentido que
## Luma sempre teve; o resto é conquistado.
var desbloqueadas: Dictionary = {"faro": true}

## Pontos de retorno por fase. A derrota devolve aqui, e a passagem de fase
## grava o início da fase nova.
var checkpoints: Dictionary = {}

## Fases já concluídas. Serve para o menu saber onde continuar.
var fases_concluidas: Array[int] = []


func tem(habilidade: String) -> bool:
	return bool(desbloqueadas.get(habilidade, false))


func desbloquear(habilidade: String) -> bool:
	if tem(habilidade):
		return false
	desbloqueadas[habilidade] = true
	var nome: String = HABILIDADES.get(habilidade, {}).get("nome", habilidade)
	habilidade_desbloqueada.emit(habilidade, nome)
	return true


## Estado das habilidades no formato que o painel (seção 4.4) desenha.
func para_painel() -> Array:
	var saida: Array = []
	for id in ["faro", "camuflagem", "nado", "esquiva"]:
		var h: Dictionary = HABILIDADES.get(id, {})
		saida.append({
			"nome": h.get("nome", id),
			"nivel": "Nível %d" % (int(h.get("nivel_painel", 0)) + 1),
			"bloqueada": not tem(id),
			"desc": h.get("desc", ""),
		})
	return saida


func ir_para_fase(numero: int) -> void:
	fase_atual = clampi(numero, FASE_1, TOTAL_FASES)
	if not fases_concluidas.has(numero - 1) and numero > FASE_1:
		fases_concluidas.append(numero - 1)
	fase_alterada.emit(fase_atual)


func concluir_fase() -> void:
	if not fases_concluidas.has(fase_atual):
		fases_concluidas.append(fase_atual)


func guardar_checkpoint(posicao: Vector2) -> void:
	checkpoints[fase_atual] = posicao


func checkpoint_de(fase: int) -> Vector2:
	return checkpoints.get(fase, Vector2.ZERO)


## Zera tudo. O menu "Novo jogo" chama isto.
func reiniciar() -> void:
	fase_atual = FASE_1
	desbloqueadas = {"faro": true}
	checkpoints = {}
	fases_concluidas = []
