extends Node
## Vitals — vida e fôlego de Luma (E02)
##
## Fica como nó filho do Player, para que o HUD escute por sinal em vez de
## ficar procurando valores na cena. Isso é o que permite trocar a Luma por
## outro personagem sem quebrar o HUD.
##
## Regra do TDE1 (seção 3.4): a vida tem 3 segmentos (as garras) e o fôlego é
## uma barra contínua. A cor nunca é o único indicador de estado — quem desenha
## é o HUD, que associa cada estado a uma forma diferente.

signal vida_alterada(atual: int, maxima: int)
signal folego_alterado(atual: float, maxima: float)
signal morreu

@export var vida_maxima: int = 3
@export var folego_maximo: float = 100.0
## Quanto o fôlego se recupera por segundo quando não está sendo gasto.
@export var recuperacao_folego: float = 14.0

var vida: int
var folego: float

var _recuperando: bool = true
## Fração de segundo em que dano é ignorado (esquiva, i-frames).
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

	if _recuperando and folego < folego_maximo:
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
	_recuperando = false
	return true


func liberar_recuperacao() -> void:
	_recuperando = true


## Usado pela camuflagem: enquanto ela drena o fôlego, a recuperação natural
## não pode competir com a drenagem — senão o fôlego ficaria parado num valor
## médio e a camuflagem nunca acabaria.
func bloquear_recuperacao() -> void:
	_recuperando = false
