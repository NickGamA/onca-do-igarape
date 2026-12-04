extends Control
## Pintura das seis telas (E09).
##
## Tudo vetorial, na paleta do TDE1. As telas de abertura e de vitória usam a
## linguagem do documento: lua cheia, água escura, silhuetas. Menu e painel
## usam caixas e tipografia, como a seção 4.2 e 4.4 descrevem.

const NOITE := Color("#101D24")
const AGUA := Color("#0E5763")
const FOLHA := Color("#63B39A")
const MARFIM := Color("#F4E8C9")
const AMBAR := Color("#E9B96E")
const CORAL := Color("#F87863")

var tela: String = ""
var quadro: int = 0
var tempo: float = 0.0
var brilho: float = 0.5
var habilidades: Array = []
## Opção selecionada em cada tela (teclado, setas ou mouse).
var opcao_menu: int = 0
var opcao_derrota: int = 0
var opcao_vitoria: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	match tela:
		"abertura":
			_desenhar_abertura()
		"menu":
			_desenhar_menu()
		"painel":
			_desenhar_painel()
		"derrota":
			_desenhar_derrota()
		"vitoria":
			_desenhar_vitoria()
		# "gameplay": não desenha nada — o HUD da layer 10 aparece por baixo


func _fonte() -> Font:
	return ThemeDB.fallback_font


func _texto(centro: Vector2, s: String, tam: int, cor: Color,
		alinhamento: int = HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var largura := size.x if alinhamento == HORIZONTAL_ALIGNMENT_CENTER else 260.0
	var x := centro.x - largura * 0.5 if alinhamento == HORIZONTAL_ALIGNMENT_CENTER else centro.x
	draw_string(_fonte(), Vector2(x, centro.y), s, alinhamento, largura, tam, cor)


## Botão com estado de seleção. O selecionado ganha fundo âmbar, borda forte e
## o marcador à esquerda; o outro fica só contornado. A diferença é de FORMA,
## não só de cor (exigência de acessibilidade da seção 3.4).
func _desenhar_botao(rotulo: String, y: float, selecionado: bool,
		largura: float, cor_destaque: Color = AMBAR) -> void:
	var cx := size.x * 0.5
	var caixa := Rect2(cx - largura * 0.5, y - 12, largura, 24)

	if selecionado:
		draw_rect(caixa, cor_destaque, true)
		draw_rect(caixa, Color(MARFIM, 0.9), false, 1.0)
		_texto(Vector2(cx, y + 5), rotulo, 12, NOITE)
		# marcador: dois triângulos, apontando para dentro
		var mx := cx - largura * 0.5 - 10
		for k in 2:
			var o := float(k) * 5.0 + sin(tempo * 4.0) * 1.5
			draw_colored_polygon(PackedVector2Array([
				Vector2(mx - o, y - 5), Vector2(mx - o + 5, y),
				Vector2(mx - o, y + 5),
			]), Color(cor_destaque, 1.0 - float(k) * 0.45))
	else:
		draw_rect(caixa, Color(NOITE, 0.55), true)
		draw_rect(caixa, Color(cor_destaque, 0.35), false, 1.0)
		_texto(Vector2(cx, y + 5), rotulo, 12, Color(MARFIM, 0.7))


func _ceu(col: Color) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), col, true)


# ------------------------------------------------------------- abertura

## Três quadros da seção 4.1: Aconchego, O Ataque, Luma Desperta.
func _desenhar_abertura() -> void:
	_ceu(NOITE)

	# lua cheia, presente nos três quadros
	var lua := Vector2(size.x * 0.5, size.y * 0.30)
	draw_circle(lua, 34.0, Color(MARFIM, 0.92))
	draw_circle(lua + Vector2(-9, -7), 5.0, Color(MARFIM, 0.55))
	draw_circle(lua + Vector2(8, 6), 3.5, Color(MARFIM, 0.5))

	# água escura ao fundo, com ondulação lenta
	for i in 4:
		var y := size.y * 0.62 + i * 9.0
		var pts := PackedVector2Array()
		for x in range(0, int(size.x) + 8, 8):
			pts.append(Vector2(x, y + sin(float(x) * 0.035 + tempo * 0.8 + float(i)) * 2.2))
		draw_polyline(pts, Color(AGUA, 0.55 - i * 0.09), 2.0, true)

	var titulo_y := size.y * 0.48

	match quadro:
		0:
			# ACONCHEGO: duas silhuetas de onça próximas, uma maior
			_desenhar_onca(Vector2(size.x * 0.40, size.y * 0.70), 1.35, Color(NOITE, 0.95))
			_desenhar_onca(Vector2(size.x * 0.55, size.y * 0.73), 0.75, Color(NOITE, 0.95))
			_texto(Vector2(size.x * 0.5, titulo_y), "A VÁRZEA", 20, AMBAR)
			_texto(Vector2(size.x * 0.5, titulo_y + 20), "antes da cheia", 11, Color(MARFIM, 0.8))
		1:
			# O ATAQUE: vulto grande e escuro avançando
			draw_rect(Rect2(0, size.y * 0.30, size.x, size.y * 0.36),
					Color(0x2A, 0x1F, 0x1A, 0.85), true)
			_desenhar_onca(Vector2(size.x * 0.5, size.y * 0.60), 2.2, Color(0x08, 0x14, 0x1A, 0.98))
			for i in 7:  # gotas de respingo
				var a := float(i) * 0.9 + tempo * 2.0
				var r := 26.0 + i * 7.0
				draw_circle(Vector2(size.x * 0.5 + cos(a) * r, size.y * 0.66 + sin(a) * r * 0.35),
						1.6, Color(MARFIM, 0.35))
			_texto(Vector2(size.x * 0.5, titulo_y), "O REMANSO", 20, CORAL)
			_texto(Vector2(size.x * 0.5, titulo_y + 20), "tomou o que era dela", 11, Color(MARFIM, 0.75))
		_:
			# LUMA DESPERTA: a onça sozinha, de pé, olhos âmbar
			_desenhar_onca(Vector2(size.x * 0.5, size.y * 0.66), 1.15, Color(AMBAR, 0.95))
			draw_circle(Vector2(size.x * 0.5 - 7, size.y * 0.60), 2.2, Color(AMBAR, 1.0))
			draw_circle(Vector2(size.x * 0.5 + 4, size.y * 0.60), 2.2, Color(AMBAR, 1.0))
			_texto(Vector2(size.x * 0.5, titulo_y), "ONÇA DO IGARAPÉ", 22, AMBAR)
			_texto(Vector2(size.x * 0.5, titulo_y + 22), "Luma desperta", 11, Color(MARFIM, 0.85))

	# indicador de avanço
	_texto(Vector2(size.x * 0.5, size.y - 26),
			"ENTER  %d/3        ESC  pular" % [quadro + 1], 10, Color(MARFIM, brilho * 0.9))


## Silhueta de onça de perfil, em formas simples. Serve de placeholder e de
## teste de composição — quando a arte chegar, vira uma textura.
func _desenhar_onca(centro: Vector2, escala: float, cor: Color) -> void:
	var e := escala
	var corpo := PackedVector2Array([
		centro + Vector2(-18, 4) * e, centro + Vector2(-12, -6) * e,
		centro + Vector2(2, -8) * e, centro + Vector2(14, -4) * e,
		centro + Vector2(18, 2) * e, centro + Vector2(14, 8) * e,
		centro + Vector2(-14, 8) * e,
	])
	draw_colored_polygon(corpo, cor)
	# cabeça
	draw_circle(centro + Vector2(17, -6) * e, 6.5 * e, cor)
	# orelhas
	draw_colored_polygon(PackedVector2Array([
		centro + Vector2(13, -11) * e, centro + Vector2(15, -16) * e, centro + Vector2(18, -11) * e,
	]), cor)
	draw_colored_polygon(PackedVector2Array([
		centro + Vector2(19, -11) * e, centro + Vector2(22, -15) * e, centro + Vector2(23, -10) * e,
	]), cor)
	# patas
	for px in [-12, -4, 6, 12]:
		draw_rect(Rect2(centro + Vector2(px, 6) * e, Vector2(3.2 * e, 7.0 * e)), cor)
	# cauda
	draw_line(centro + Vector2(-18, 2) * e, centro + Vector2(-28, -4) * e, cor, 3.0 * e, true)


# ---------------------------------------------------------------- menu

func _desenhar_menu() -> void:
	_ceu(NOITE)
	# faixa de água no rodapé
	draw_rect(Rect2(0, size.y * 0.70, size.x, size.y * 0.30), Color(AGUA, 0.65), true)
	for i in 3:
		var y := size.y * 0.72 + i * 8.0
		var pts := PackedVector2Array()
		for x in range(0, int(size.x) + 8, 8):
			pts.append(Vector2(x, y + sin(float(x) * 0.04 + tempo * 0.7) * 2.0))
		draw_polyline(pts, Color(FOLHA, 0.20 - i * 0.05), 1.5, true)

	_desenhar_onca(Vector2(size.x * 0.5, size.y * 0.34), 1.5, Color(NOITE, 0.9))

	_texto(Vector2(size.x * 0.5, size.y * 0.22), "ONÇA DO IGARAPÉ", 26, AMBAR)
	_texto(Vector2(size.x * 0.5, size.y * 0.22 + 18), "uma jornada na várzea alagada", 10, Color(MARFIM, 0.65))

	# botões da seção 4.2
	var opcoes := ["JOGAR", "HABILIDADES"]
	var y := size.y * 0.52
	for i in opcoes.size():
		_desenhar_botao(opcoes[i], y, i == opcao_menu, 156.0)
		y += 28.0

	_texto(Vector2(size.x * 0.5, size.y - 18),
			"ENTER  jogar        TAB  habilidades", 9, Color(MARFIM, 0.6))


# -------------------------------------------------------------- painel

func _desenhar_painel() -> void:
	# A seção 4.4 pede painel escurecido a 85% de opacidade sobre o jogo.
	draw_rect(Rect2(Vector2.ZERO, size), Color(NOITE, 0.86), true)

	_texto(Vector2(size.x * 0.5, 40), "HABILIDADES INSTINTIVAS", 15, AMBAR)
	draw_line(Vector2(size.x * 0.5 - 120, 48), Vector2(size.x * 0.5 + 120, 48),
			Color(AMBAR, 0.35), 1.0, true)

	var y := 70.0
	for i in habilidades.size():
		var h: Dictionary = habilidades[i]
		var bloqueada: bool = h.get("bloqueada", false)
		draw_rect(Rect2(52, y, size.x - 104, 44), Color(AGUA, 0.22 if not bloqueada else 0.10), true)
		draw_rect(Rect2(52, y, size.x - 104, 44),
				Color(FOLHA, 0.5) if not bloqueada else Color(MARFIM, 0.16), false, 1.0)

		# caixa de checagem (seção 4.4: "caixas de checagem de desbloqueio")
		var cx := 66.0
		draw_rect(Rect2(cx, y + 16, 12, 12),
				Color(FOLHA, 0.85) if not bloqueada else Color(0, 0, 0, 0), true)
		draw_rect(Rect2(cx, y + 16, 12, 12),
				Color(FOLHA, 0.85) if not bloqueada else Color(MARFIM, 0.35), false, 1.0)
		if not bloqueada:
			draw_line(Vector2(cx + 2, y + 22), Vector2(cx + 5, y + 26), NOITE, 2.0, true)
			draw_line(Vector2(cx + 5, y + 26), Vector2(cx + 10, y + 18), NOITE, 2.0, true)

		var cor_nome := MARFIM if not bloqueada else Color(MARFIM, 0.45)
		draw_string(_fonte(), Vector2(cx + 20, y + 18), h["nome"],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 12, cor_nome)
		draw_string(_fonte(), Vector2(cx + 20, y + 33), h["desc"],
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 160, 9, Color(MARFIM, 0.6))
		draw_string(_fonte(), Vector2(size.x - 130, y + 18), h["nivel"],
				HORIZONTAL_ALIGNMENT_RIGHT, 70, 9,
				Color(FOLHA, 0.9) if not bloqueada else Color(MARFIM, 0.3))
		y += 50.0

	_texto(Vector2(size.x * 0.5, size.y - 16),
			"TAB ou ESC  fechar", 9, Color(MARFIM, 0.6))


# ------------------------------------------------------------- derrota

func _desenhar_derrota() -> void:
	# escurece a cena do jogo por baixo
	draw_rect(Rect2(Vector2.ZERO, size), Color(NOITE, 0.90), true)

	# vinheta avermelhada nas bordas (seção 4.5): escurece as quinas com coral
	for i in range(10):
		var f := float(i) / 10.0
		var m := 70.0 * (1.0 - f)
		var a := int(38 * (1.0 - f))
		draw_rect(Rect2(0, 0, size.x, m), Color(0xF8, 0x78, 0x63, a), true)
		draw_rect(Rect2(0, size.y - m, size.x, m), Color(0xF8, 0x78, 0x63, a), true)

	# garra riscada: o motivo visual da vida (seção 3.4)
	for i in 3:
		var x := size.x * 0.5 - 26 + i * 26
		draw_line(Vector2(x, 78), Vector2(x + 9, 128), Color(CORAL, 0.30), 5.0, true)

	_texto(Vector2(size.x * 0.5, size.y * 0.42), "A CHEIA NÃO PERDOA", 20, CORAL)
	_texto(Vector2(size.x * 0.5, size.y * 0.42 + 22),
			"Luma caiu. O igarapé espera.", 10, Color(MARFIM, 0.75))

	var y := size.y * 0.60
	for i in 2:
		var rotulo := "TENTAR NOVAMENTE"
		if i == 1:
			rotulo = "MENU"
		_desenhar_botao(rotulo, y, i == opcao_derrota, 164.0, CORAL)
		y += 28.0

	_texto(Vector2(size.x * 0.5, size.y - 18),
			"ENTER  tentar novamente        ESC  menu", 9, Color(MARFIM, 0.6))


# ------------------------------------------------------------- vitória

func _desenhar_vitoria() -> void:
	# alvorecer: gradiente de noite para âmbar, feito em faixas
	var passos := 14
	for i in passos:
		var t := float(i) / float(passos)
		var cor := NOITE.lerp(Color(0x7A, 0x4A, 0x2E), t * 0.9)
		draw_rect(Rect2(0, size.y * t / float(passos) * 0.85, size.x,
				size.y / float(passos) * 0.85 + 1), cor, true)
	# sol nascendo
	draw_circle(Vector2(size.x * 0.5, size.y * 0.72), 28.0, Color(AMBAR, 0.95))
	draw_circle(Vector2(size.x * 0.5, size.y * 0.72), 44.0, Color(AMBAR, 0.16))

	# água refletindo
	draw_rect(Rect2(0, size.y * 0.72, size.x, size.y * 0.28), Color(AGUA, 0.55), true)
	for i in 5:
		var y := size.y * 0.74 + i * 7.0
		var pts := PackedVector2Array()
		for x in range(0, int(size.x) + 8, 8):
			pts.append(Vector2(x, y + sin(float(x) * 0.04 + tempo * 0.6) * 1.8))
		draw_polyline(pts, Color(AMBAR, 0.22 - i * 0.04), 1.5, true)

	_desenhar_onca(Vector2(size.x * 0.5, size.y * 0.66), 1.0, Color(NOITE, 0.92))

	_texto(Vector2(size.x * 0.5, size.y * 0.24), "O TERRITÓRIO É DELA", 20, AMBAR)
	_texto(Vector2(size.x * 0.5, size.y * 0.24 + 22),
			"O Colosso do Remanso recuou. A várzea respira.", 10, Color(MARFIM, 0.85))

	_desenhar_botao("MENU", size.y * 0.46, true, 148.0)

	_texto(Vector2(size.x * 0.5, size.y - 18), "ENTER  voltar ao menu", 9, Color(MARFIM, 0.6))
