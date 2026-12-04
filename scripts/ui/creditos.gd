extends Control
## Cena de vitória e créditos (E16).
##
## O TDE1 pede (seção 4.6) que a vitória seja o desfecho narrativo: Luma
## iluminada pelo amanhecer, o Colosso indo embora, e a mensagem de que o
## equilíbrio voltou. Aqui isso é uma cena, não uma tela de botão:
##
##   1. A imagem entra escurecida e clareia enquanto o texto sobe — o dia
##      nascendo é o próprio efeito de transição.
##   2. A mensagem principal fica parada no meio (é o que o jogador precisa
##      ler), e os créditos sobem por cima dela em letreiro.
##   3. Quando o letreiro termina, o botão de menu aparece.
##
## Por que letreiro e não lista estática: é o único jeito de caber narrativa
## E créditos sem que o jogador pule o texto por já ter lido tudo de uma vez.
## A leitura é guiada pelo movimento.
##
## O jogador pode acelerar/segurar o letreiro com Enter — e pular no fim.

signal pediu_menu

const VELOCIDADE := 26.0        ## px/s do letreiro (lento de propósito)
const CORTINA := 0.92           ## quanto a imagem escurece no início
const TEMPO_CLEAR := 3.2        ## segundos para o amanhecer "nascer"

var imagem: Texture2D = null
var _tempo: float = 0.0
var _rolagem: float = 0.0
var _acabou: bool = false
var _pediu: bool = false

const NOITE := Color("#101D24")
const MARFIM := Color("#F4E8C9")
const AMBAR := Color("#E9B96E")
const FOLHA := Color("#63B39A")
const CORAL := Color("#F87863")

## Texto do letreiro, na ordem em que sobe.
## `tipo` decide o estilo: titulo, corpo, credito, papel.
var LINHAS := [
	{"t": "titulo", "s": "LUMA VENCEU"},
	{"t": "corpo", "s": "O Colosso do Remanso deixou o lago."},
	{"t": "corpo", "s": "O remanso volta a correr, e a várzea respira."},
	{"t": "vazio", "s": ""},
	{"t": "corpo", "s": "Luma não tomou o território: devolveu o equilíbrio"},
	{"t": "corpo", "s": "a quem sempre pertenceu — ao igarapé."},
	{"t": "vazio", "s": ""},
	{"t": "vazio", "s": ""},
	{"t": "titulo", "s": "CRÉDITOS"},
	{"t": "vazio", "s": ""},
	{"t": "papel", "s": "DESENVOLVIMENTO"},
	{"t": "credito", "s": "Nícolas Gama Giglioli"},
	{"t": "credito", "s": "Rafael Lima Neves"},
	{"t": "vazio", "s": ""},
	{"t": "papel", "s": "ORIENTAÇÃO"},
	{"t": "credito", "s": "Professor Júlio César"},
	{"t": "vazio", "s": ""},
	{"t": "vazio", "s": ""},
	{"t": "papel", "s": "ONÇA DO IGARAPÉ"},
	{"t": "corpo", "s": "Uma jornada na várzea alagada"},
]
const ENTRELINHA := 26.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


## Prepara a cena para ser mostrada de novo.
func preparar() -> void:
	_tempo = 0.0
	_rolagem = 0.0
	_acabou = false
	_pediu = false
	visible = true


func _process(delta: float) -> void:
	_tempo += delta
	if not _acabou:
		# Segurar Enter acelera 4x: quem já leu não fica preso.
		var rapidez: float = 4.0 if Input.is_action_pressed("interact") else 1.0
		_rolagem += VELOCIDADE * rapidez * delta
		if _rolagem > _altura_total():
			_rolagem = _altura_total()
			_acabou = true
	elif not _pediu:
		if (Input.is_action_pressed("interact")
				or Input.is_action_pressed("ui_accept")
				or Input.is_key_pressed(KEY_ENTER)):
			_pediu = true
			pediu_menu.emit()
	queue_redraw()


func _altura_total() -> float:
	return float(LINHAS.size()) * ENTRELINHA


func _draw() -> void:
	var size := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, size), NOITE, true)

	# --- a imagem, clareando conforme o amanhecer chega
	if imagem != null:
		_desenhar_capa(size)
	# véu que começa escuro e clareia: é a transição da noite para o dia
	var claro: float = clampf(_tempo / TEMPO_CLEAR, 0.0, 1.0)
	var veu: float = CORTINA * (1.0 - claro)
	draw_rect(Rect2(Vector2.ZERO, size), Color(NOITE, veu), true)

	# raios de sol crescendo do canto de cima
	if claro > 0.0:
		var origem := Vector2(size.x * 0.78, -20.0)
		for i in 7:
			var a: float = 1.9 + float(i) * 0.10
			var comprimento: float = 420.0 * claro
			var fim := origem + Vector2(cos(a), sin(a)) * comprimento
			draw_line(origem, fim, Color(AMBAR, 0.05 + 0.02 * float(i)), 16.0, true)

	# --- letreiro
	_desenhar_letreiro(size)

	# --- instrução / botão
	if _acabou and not _pediu:
		var brilho: float = 0.5 + 0.4 * sin(_tempo * 3.0)
		draw_rect(Rect2(size.x * 0.5 - 76, size.y - 44, 152, 24),
				Color(NOITE, 0.75), true)
		draw_rect(Rect2(size.x * 0.5 - 76, size.y - 44, 152, 24),
				Color(AMBAR, 0.5 + 0.3 * brilho), false, 1.0)
		draw_string(ThemeDB.fallback_font,
				Vector2(size.x * 0.5 - 54, size.y - 28), "ENTER  menu",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MARFIM)
	else:
		draw_string(ThemeDB.fallback_font, Vector2(20, size.y - 14),
				"ENTER (segure) acelera", HORIZONTAL_ALIGNMENT_LEFT, -1, 9,
				Color(MARFIM, 0.45))


func _desenhar_letreiro(size: Vector2) -> void:
	var topo: float = size.y - _rolagem
	for i in LINHAS.size():
		var linha: Dictionary = LINHAS[i]
		var y: float = topo + float(i) * ENTRELINHA
		# fora da tela: não desenha
		if y < -ENTRELINHA or y > size.y + ENTRELINHA:
			continue
		var texto: String = linha["s"]
		if texto == "":
			continue
		var tipo: String = linha["t"]
		var cor := MARFIM
		var tam := 11
		match tipo:
			"titulo":
				cor = AMBAR
				tam = 20
			"papel":
				cor = FOLHA
				tam = 9
			"credito":
				cor = MARFIM
				tam = 13
			_:
				cor = Color(MARFIM, 0.88)
				tam = 11

		# fundo atrás do texto: a imagem é clara e o letreiro precisa ser lido
		var largura_texto: float = float(texto.length()) * float(tam) * 0.52
		if tipo in ["titulo", "credito", "papel"]:
			draw_rect(Rect2(size.x * 0.5 - largura_texto * 0.5 - 10, y - tam,
					largura_texto + 20, float(tam) + 8), Color(NOITE, 0.62), true)

		draw_string(ThemeDB.fallback_font,
				Vector2(size.x * 0.5 - largura_texto * 0.5, y), texto,
				HORIZONTAL_ALIGNMENT_LEFT, -1, tam, cor)


## Imagem cobrindo a tela sem deformar.
func _desenhar_capa(size: Vector2) -> void:
	var t := imagem.get_size()
	if t.x <= 0.0 or t.y <= 0.0:
		return
	var escala: float = maxf(size.x / t.x, size.y / t.y)
	var destino := Vector2(t.x * escala, t.y * escala)
	draw_texture_rect(imagem, Rect2((size - destino) * 0.5, destino), false)
