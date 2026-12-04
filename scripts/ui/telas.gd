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
## Opção selecionada em cada tela com menu (mouse/WASD/setas).
var opcao_menu: int = 0
var opcao_derrota: int = 0
var opcao_vitoria: int = 0
## Habilidade em exibição na tela de aprendizado.
var habilidade: String = ""
## Fase destacada na tela de escolha de fase.
var fase_escolhida: int = 0
## Opção destacada no menu de pausa.
var opcao_pausa: int = 0
## A pausa está mostrando o painel de habilidades?
var mostrar_habilidades: bool = false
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


## A progressão mora num autoload que não existe em teste `-s`. Ver
## scripts/game/prog.gd para o porquê. Aqui só o atalho.
func _p() -> Node:
	return get_tree().root.get_node_or_null("Progressao")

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
		d.habilidades = _p().para_painel()
		d.opcao_menu = opcao_menu
		d.opcao_derrota = opcao_derrota
		d.opcao_vitoria = opcao_vitoria
		d.habilidade = habilidade
		d.fase_escolhida = fase_escolhida
		d.opcao_pausa = opcao_pausa
		d.mostrar_habilidades = mostrar_habilidades
		d.queue_redraw()


func mostrar_tela(nome: String) -> void:
	tela = nome
	quadro = 0
	opcao_menu = 0
	opcao_derrota = 0
	opcao_vitoria = 0


func quadro_abertura(n: int) -> void:
	quadro = n


## Mouse: devolve quais botões estão sob o cursor e em que opção.
func opcao_no_ponto(ponto: Vector2) -> int:
	var r := Rect2()
	var y := 0.0
	if tela == "menu":
		y = 360.0 * 0.52
		for i in 3:              # JOGAR, HABILIDADES, ESCOLHER FASE
			r = Rect2(640.0 * 0.5 - 78, y - 13, 156, 26)
			if r.has_point(ponto):
				return i
			y += 28.0
	elif tela == "derrota":
		y = 360.0 * 0.60
		for i in 2:
			r = Rect2(640.0 * 0.5 - 82, y - 13, 164, 26)
			if r.has_point(ponto):
				return i
			y += 28.0
	elif tela == "vitoria":
		r = Rect2(640.0 * 0.5 - 74, 360.0 * 0.46 - 13, 148, 26)
		if r.has_point(ponto):
			return 0
	elif tela == "painel" and not mostrar_habilidades:
		# quatro opções do menu de pausa
		var base: float = 360.0 * 0.42
		for i in 4:
			r = Rect2(640.0 * 0.5 - 90, base + i * 30.0 - 13, 180, 26)
			if r.has_point(ponto):
				return i
		return -1
	elif tela == "fases":
		# os três cartões de escolha de fase
		var largura := 168.0
		var altura := 132.0
		var espaco := 14.0
		var total := 3 * largura + 2 * espaco
		var x0 := (640.0 - total) * 0.5
		for i in 3:
			r = Rect2(x0 + i * (largura + espaco), 74.0, largura, altura)
			if r.has_point(ponto):
				return i + 1
	return -1


func marcar_desbloqueada(indice: int) -> void:
	if indice >= 0 and indice < habilidades.size():
		habilidades[indice]["bloqueada"] = false
