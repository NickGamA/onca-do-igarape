extends Control
## Pintura do HUD (E02).
##
## Este nó é quem desenha. Ele é um Control dentro do CanvasLayer do HUD,
## justamente porque CanvasLayer não tem _draw() — só CanvasItem tem.
##
## Tudo é vetorial (draw_*), então o HUD não borra em nenhuma resolução e não
## depende de arte pronta. Quando a arte final do TDE1 chegar (figura 8),
## cada peça vira uma textura sem mudar a lógica.

const AMBAR := Color("#E9B96E")
const FOLHA := Color("#63B39A")
const MARFIM := Color("#F4E8C9")
const CORAL := Color("#F87863")
const NOITE := Color("#101D24")

var vida: int = 3
var vida_max: int = 3
var folego: float = 100.0
var folego_max: float = 100.0

## Barra do chefe (seção 3.4 do TDE1: "barra horizontal larga surge no terço
## superior central da tela com o nome do oponente"). Some quando não há chefe.
var chefe_visivel: bool = false
var chefe_nome: String = ""
var chefe_fracao: float = 1.0
var chefe_fase: String = ""
## Verdadeiro na janela de punição: é a única hora em que o chefe toma dano.
var chefe_vulneravel: bool = false

var _brilho: float = 0.0   # pulso ao perder vida


func _ready() -> void:
	# O Control precisa cobrir a tela inteira para desenhar em qualquer ponto.
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func atualizar(nova_vida: int, novo_max: int, novo_folego: float, folego_maximo: float) -> void:
	if nova_vida < vida:
		_brilho = 0.28
	vida = nova_vida
	vida_max = novo_max
	folego = novo_folego
	folego_max = folego_maximo
	queue_redraw()


func _process(delta: float) -> void:
	if _brilho > 0.0:
		_brilho = maxf(_brilho - delta, 0.0)
		queue_redraw()


func _draw() -> void:
	_desenhar_garras(Vector2(16, 20))
	_desenhar_folego(Vector2(16, 38))
	_desenhar_seletor(Vector2(30, size.y - 34))
	if chefe_visivel:
		_desenhar_barra_chefe()


## Barra do chefe. Larga, no terço superior central. A cor é Alerta Coral
## (tabela 1 do TDE1), e a fase aparece escrita abaixo — não só na cor,
## respeitando a nota de acessibilidade da seção 3.4.
func _desenhar_barra_chefe() -> void:
	var largura := 260.0
	var altura := 8.0
	var x := (size.x - largura) * 0.5
	var y := size.y * 0.08

	# fundo escuro com folga para o nome
	draw_rect(Rect2(x - 4, y - 14, largura + 8, altura + 22), Color(NOITE, 0.72), true)

	draw_rect(Rect2(x, y, largura, altura), Color(NOITE, 0.9), true)
	if chefe_fracao > 0.0:
		draw_rect(Rect2(x, y, largura * clampf(chefe_fracao, 0.0, 1.0), altura), CORAL, true)
	draw_rect(Rect2(x, y, largura, altura), Color(CORAL, 0.9), false, 1.0)

	var fonte := ThemeDB.fallback_font
	draw_string(fonte, Vector2(x, y - 3), chefe_nome,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 9, MARFIM)
	var rotulo := "VULNERÁVEL" if chefe_vulneravel else "BLINDADA"
	var cor_rot := AMBAR if chefe_vulneravel else Color(MARFIM, 0.55)
	draw_string(fonte, Vector2(x + largura, y - 3), rotulo,
			HORIZONTAL_ALIGNMENT_RIGHT, 90, 8, cor_rot)
	# Na janela, um pulso na borda da barra: a informação não depende do texto.
	if chefe_vulneravel:
		var pulso := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 120.0)
		draw_rect(Rect2(x - 3, y - 3, largura + 6, altura + 6),
				Color(AMBAR, 0.35 + 0.3 * pulso), false, 1.5)


## Vida em 3 garras. Cheia = âmbar sólido. Vazia = apenas contorno.
## A redundância de FORMA (sólido x vazado) é a exigência de acessibilidade:
## quem não distingue âmbar de fundo ainda percebe o que está cheio.
func _desenhar_garras(origem: Vector2) -> void:
	var escala := 1.0
	if _brilho > 0.0 and int(_brilho * 24.0) % 2 == 0:
		escala = 1.16

	for i in vida_max:
		var x := origem.x + float(i) * 21.0
		var cheia := i < vida

		var pts := PackedVector2Array([
			Vector2(x, 0), Vector2(x + 5, -3), Vector2(x + 11, -1),
			Vector2(x + 13, 4), Vector2(x + 9, 11), Vector2(x + 4, 13),
			Vector2(x - 1, 8), Vector2(x - 3, 3),
		])

		var centro := Vector2(x + 5, 5)
		for j in pts.size():
			pts[j] = centro + (pts[j] - centro) * escala

		var fechado := pts.duplicate()
		fechado.append(pts[0])

		if cheia:
			draw_colored_polygon(pts, AMBAR)
			draw_polyline(fechado, AMBAR.darkened(0.4), 1.0, true)
		else:
			draw_polyline(fechado, Color(AMBAR, 0.45), 1.5, true)


## Barra de fôlego. O contorno muda de cor abaixo de 25% — mas o contorno
## continua existindo mesmo vazio, então a informação não depende da cor.
func _desenhar_folego(origem: Vector2) -> void:
	var largura := 76.0
	var altura := 6.0

	draw_rect(Rect2(origem, Vector2(largura, altura)), Color(NOITE, 0.78), true)

	var proporcao: float = clampf(folego / maxf(folego_max, 1.0), 0.0, 1.0)
	if proporcao > 0.0:
		draw_rect(Rect2(origem, Vector2(largura * proporcao, altura)), FOLHA, true)

	var cor: Color = FOLHA if proporcao >= 0.25 else CORAL
	draw_rect(Rect2(origem, Vector2(largura, altura)), Color(cor, 0.9), false, 1.0)


## Seletor circular da habilidade equipada. Ícone provisório: pegada
## (Rastro Sensorial é a primeira habilidade desbloqueada no TDE1).
func _desenhar_seletor(centro: Vector2) -> void:
	var raio := 15.0
	draw_circle(centro, raio, Color(NOITE, 0.75))
	draw_arc(centro, raio, 0.0, TAU, 30, Color(AMBAR, 0.7), 1.5, true)

	var cor_icone := Color(MARFIM, 0.92)
	draw_circle(centro + Vector2(-3, 2), 2.6, cor_icone)
	draw_circle(centro + Vector2(1, 4), 2.2, cor_icone)
	draw_circle(centro + Vector2(4, 1), 1.9, cor_icone)
