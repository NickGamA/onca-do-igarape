extends Control
## Tela de abertura de fase (E15): imagem + legenda.
##
## O TDE1 pede que cada fase comece com uma imagem ilustrada e um texto curto
## (seção 4.1). A função dela não é decorar: é dar ao jogador o que olhar
## antes de agir. A legenda diz o que importa — uma dica, um pedaço da
## história — enquanto a imagem mostra o lugar.
##
## Regra do texto: NO MÁXIMO duas linhas. Uma abertura longa é lida como
## pausa e o jogador aperta Enter sem ler. O que não couber em duas linhas é
## história para outro lugar.
##
## Regra da imagem: ela é desenhada preenchendo a tela (cover), não esticada.
## Esticar uma arte 16:9 num viewport 16:9 está certo hoje, mas se o projeto
## mudar de resolução amanhã a imagem deforma em silêncio.

signal terminou

const DURACAO_MINIMA := 0.35   ## impede o Enter da abertura de pular tudo

var imagem: Texture2D = null
var titulo: String = ""
var legenda: String = ""
var _tempo: float = 0.0
var _saindo: bool = false

const NOITE := Color("#101D24")
const MARFIM := Color("#F4E8C9")
const AMBAR := Color("#E9B96E")
const FOLHA := Color("#63B39A")


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


## Prepara a tela para uma NOVA abertura.
##
## O nó é o mesmo objeto a cada fase — ele não é recriado. Sem este reset,
## `_saindo` ficava true depois da primeira abertura e a segunda nunca mais
## fechava: o jogador apertava Enter e nada acontecia.
func preparar() -> void:
	_saindo = false
	_tempo = 0.0
	visible = true


func _process(delta: float) -> void:
	_tempo += delta
	queue_redraw()
	if _saindo:
		return
	if _tempo < DURACAO_MINIMA:
		return
	# Enter/E/Espaço/clique avançam. Espaço é aceitável aqui: o jogo está
	# pausado, então não existe esquiva para disparar por engano.
	if (Input.is_action_pressed("interact")
			or Input.is_action_pressed("ui_accept")
			or Input.is_key_pressed(KEY_ENTER)
			or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		_fechar()


## O gerenciador pode fechar de fora (testes e automação).
func fechar() -> void:
	_fechar()


func _fechar() -> void:
	if _saindo:
		return
	_saindo = true
	terminou.emit()


func _draw() -> void:
	var size := get_viewport_rect().size

	# fundo de segurança: se a imagem faltar, ainda é legível
	draw_rect(Rect2(Vector2.ZERO, size), NOITE, true)

	if imagem != null:
		_desenhar_capa(size)
	else:
		draw_circle(size * 0.5, 90.0, Color(0.0, 0.0, 0.0, 0.2))

	# véu escuro na parte de baixo: a legenda precisa de contraste, e a arte
	# costuma ser clara nas bordas inferiores (areia, água, folhagem)
	var altura_faixa := size.y * 0.42
	for i in 24:
		var f := float(i) / 24.0
		draw_rect(Rect2(0, size.y - altura_faixa + f * altura_faixa,
				size.x, altura_faixa / 24.0 + 1.0),
				Color(NOITE, 0.88 * f), true)

	# título
	draw_string(ThemeDB.fallback_font, Vector2(28, size.y * 0.56), titulo,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 18, AMBAR)

	# legenda: quebra em linhas de largura fixa
	var linhas: Array = _quebrar(legenda, 78)
	var y := size.y * 0.56 + 22.0
	for l in linhas:
		draw_string(ThemeDB.fallback_font, Vector2(28, y), l,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(MARFIM, 0.9))
		y += 14.0

	# convite a continuar, piscando devagar
	if not _saindo and _tempo >= DURACAO_MINIMA:
		var brilho: float = 0.45 + 0.35 * sin(_tempo * 3.0)
		draw_string(ThemeDB.fallback_font,
				Vector2(size.x - 190, size.y - 16), "ENTER  começar",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(FOLHA, brilho))


## Desenha a imagem cobrindo a tela sem deformar (crop centralizado).
func _desenhar_capa(size: Vector2) -> void:
	var t := imagem.get_size()
	if t.x <= 0.0 or t.y <= 0.0:
		return
	var escala: float = maxf(size.x / t.x, size.y / t.y)
	var destino := Vector2(t.x * escala, t.y * escala)
	var offset := (size - destino) * 0.5
	draw_texture_rect(imagem, Rect2(offset, destino), false)


## Quebra o texto em linhas de até `largura` caracteres, sem cortar palavra.
func _quebrar(texto: String, largura: int) -> Array:
	var saida: Array = []
	var atual := ""
	for palavra in texto.split(" ", false):
		if atual.length() == 0:
			atual = palavra
		elif atual.length() + 1 + palavra.length() <= largura:
			atual += " " + palavra
		else:
			saida.append(atual)
			atual = palavra
	if atual.length() > 0:
		saida.append(atual)
	return saida
