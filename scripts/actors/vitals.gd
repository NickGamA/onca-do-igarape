extends Node
## Vitals — vida e fôlego de Luma (E02, corrigido na E07)
##
## Fica como nó filho do Player, para que o HUD escute por sinal em vez de
## ficar procurando valores na cena.
##
## Regra do TDE1 (seção 3.4): a vida tem 3 segmentos (as garras) e o fôlego é
## uma barra contínua.
##
## --- Correção da E07 -----------------------------------------------------
## A recuperação era um booleano (`_recuperando`) desligado por qualquer gasto.
## Isso funcionava quando só havia ações pontuais (atacar, esquivar), mas
## quebrou quando a natação passou a gastar a CADA FRAME: o último `gastar`
## desligava a recuperação, e nadar mantinha desligado para sempre. Ao sair da
## água, a barra ficava parada no valor em que estava.
##
## Agora o gasto ABRE uma janela de pausa curta em vez de travar um estado.
## A pausa existe porque sem ela a recuperação competiria com a drenagem e a
## camuflagem nunca acabaria — que era o motivo original do booleano.

signal vida_alterada(atual: int, maxima: int)
signal folego_alterado(atual: float, maxima: float)
signal morreu

@export var vida_maxima: int = 3
@export var folego_maximo: float = 100.0
## Quanto o fôlego se recupera por segundo quando não está sendo gasto.
@export var recuperacao_folego: float = 14.0
## Tempo sem gastar antes de a recuperação voltar. Curto de propósito: o
## jogador tem de sentir que a barra volta, não que ela demora a "religar".
@export var pausa_recuperacao: float = 0.35

var vida: int
var folego: float

## Segundos restantes de pausa. Zero significa "pode recuperar".
var _pausa: float = 0.0
var _invencivel: float = 0.0


func _ready() -> void:
	vida = vida_maxima
	folego = folego_maximo
	# espera um frame para que o HUD já tenha conectado os sinais
	emitir_tudo.call_deferred()


func emitir_tudo() -> void:
	vida_alterada.emit(vida, vida_maxima)
	folego_alterado.emit(folego, folego_maximo)


func _process(delta: float) -> void:
	if _invencivel > 0.0:
		_invencivel = maxf(_invencivel - delta, 0.0)

	if _pausa > 0.0:
		_pausa = maxf(_pausa - delta, 0.0)

	# Recupera sempre que a pausa acabou. Não existe mais estado "travado":
	# se algo parar de gastar, a barra volta sozinha no frame seguinte à pausa.
	if _pausa <= 0.0 and folego < folego_maximo:
		folego = minf(folego + recuperacao_folego * delta, folego_maximo)
		folego_alterado.emit(folego, folego_maximo)


## Janela de invulnerabilidade. Não zera as anteriores: soma o maior valor,
## para uma esquiva no meio de um i-frame não encurtar a proteção.
func ficar_invencivel(segundos: float) -> void:
	_invencivel = maxf(_invencivel, segundos)


func esta_invencivel() -> bool:
	return _invencivel > 0.0


func receber_dano(quantidade: int = 1, invulneravel: bool = false) -> void:
	if invulneravel or _invencivel > 0.0 or vida <= 0:
		return
	vida = maxi(vida - quantidade, 0)
	vida_alterada.emit(vida, vida_maxima)
	if vida == 0:
		morreu.emit()


## Dano que ignora invencibilidade. Usado pelo aperto da captura: presa, o
## i-frame da esquiva não deve deixar o jogador imune enquanto a Sucuri aperta.
func forcar_dano(quantidade: int = 1) -> void:
	if vida <= 0:
		return
	vida = maxi(vida - quantidade, 0)
	vida_alterada.emit(vida, vida_maxima)
	if vida == 0:
		morreu.emit()


func curar(quantidade: int = 1) -> void:
	vida = mini(vida + quantidade, vida_maxima)
	vida_alterada.emit(vida, vida_maxima)


func tem_folego(quantidade: float) -> bool:
	return folego >= quantidade


func gastar_folego(quantidade: float) -> bool:
	if folego < quantidade:
		return false
	folego -= quantidade
	folego_alterado.emit(folego, folego_maximo)
	_pausa = pausa_recuperacao
	return true


## Compatibilidade: código antigo chama estes dois ao entrar e sair de ações
## que seguram o fôlego (a camuflagem, por exemplo). Agora eles só controlam a
## pausa — nunca deixam a recuperação presa em "desligada" para sempre.
func liberar_recuperacao() -> void:
	_pausa = 0.0


func bloquear_recuperacao() -> void:
	# Durante a camuflagem, a pausa segue sendo renovada pelo gasto a cada
	# frame; aqui basta garantir que ela não caia a zero no meio da ação.
	_pausa = maxf(_pausa, pausa_recuperacao)


## Drenagem contínua (natação, camuflagem): gasta sem zerar a barra de vez e
## sem travar a recuperação depois. Devolve quanto realmente foi gasto.
func drenar_folego(por_segundo: float, delta: float, minimo: float = 0.0) -> float:
	var alvo := por_segundo * delta
	if alvo <= 0.0:
		return 0.0
	var disponivel := maxf(folego - minimo, 0.0)
	var gasto := minf(alvo, disponivel)
	if gasto <= 0.0:
		return 0.0
	folego -= gasto
	if folego < 0.0:
		folego = 0.0
	folego_alterado.emit(folego, folego_maximo)
	_pausa = pausa_recuperacao
	return gasto


func esta_recuperando() -> bool:
	return _pausa <= 0.0


func pausa_restante() -> float:
	return _pausa
