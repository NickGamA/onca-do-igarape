extends CanvasLayer
## Desenho das telas de interface (E09)
##
## Cada tela da seção 4 do TDE1 é desenhada aqui, em código, com a paleta do
## jogo. Sem arte ainda — e de propósito: quando a arte chegar, cada bloco
## vira uma textura e a lógica não muda.
##
## Por que desenhar em vez de montar cenas de UI: são seis telas simples
## (texto centralizado, três botões, uma grade de habilidades). Seis .tscn com
## Control e Label cada uma daria mais arquivos que conteúdo, e nenhuma delas
## tem comportamento próprio — todas só desenham e chamam o gerenciador.

const NOITE := Color("#101D24")
const AGUA := Color("#0E5763")
const FOLHA := Color("#63B39A")
const MARFIM := Color("#F4E8C9")
const AMBAR := Color("#E9B96E")
const CORAL := Color("#F87863")

var tela: String = "abertura"
var quadro: int = 0
var _tempo: float = 0.0
var _brilho: float = 0.0

## Habilidades da seção 4.4, com o estado de desbloqueio.
var habilidades := [
	{"nome": "Rastro Sensorial", "nivel": "Nível 1", "bloqueada": false,
	 "desc": "Parar 2 s revela pegadas, marcas de garra e carcaças em âmbar."},
	{"nome": "Camuflagem", "nivel": "Nível 2", "bloqueada": false,
	 "desc": "Translúcida dentro da vegetação alta. Atacar revela."},
	{"nome": "Nado Silencioso", "nivel": "Nível 3", "bloqueada": false,
	 "desc": "Atravessa água sem perturbar o leito nem atrair o cardume."},
	{"nome": "Mordida Craniana", "nivel": "Nível 4", "bloqueada": true,
	 "desc": "Dano massivo sobre o dorso exposto, na janela de punição."},
]


func _ready() -> void:
	layer = 100
	var desenho := Control.new()
	desenho.name = "Desenho"
	desenho.set_anchors_preset(Control.PRESET_FULL_RECT)
	desenho.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desenho.set_script(load("res://scripts/ui/telas_desenho.gd"))
	add_child(desenho)
	# o HUD do jogo fica na layer 10; esta camada cobre tudo
	_sincronizar()


func _process(delta: float) -> void:
	_tempo += delta
	if tela == "abertura":
		_brilho = 0.5 + 0.5 * sin(_tempo * 1.6)
	_sincronizar()


func _sincronizar() -> void:
	var d := get_node_or_null("Desenho")
	if d:
		d.tela = tela
		d.quadro = quadro
		d.tempo = _tempo
		d.brilho = _brilho
		d.habilidades = habilidades
		d.queue_redraw()


func mostrar_tela(nome: String) -> void:
	tela = nome
	quadro = 0


func quadro_abertura(n: int) -> void:
	quadro = n


func marcar_desbloqueada(indice: int) -> void:
	if indice >= 0 and indice < habilidades.size():
		habilidades[indice]["bloqueada"] = false
