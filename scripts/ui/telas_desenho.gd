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
## Habilidade que a tela de aprendizado está mostrando.
var habilidade: String = ""
## Fase destacada na tela de escolha de fase.
var fase_escolhida: int = 0
## Opção destacada no menu de pausa.
var opcao_pausa: int = 0
## A pausa está mostrando o painel de habilidades (sub-tela)?
var mostrar_habilidades: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	match tela:
		"abertura":
			_desenhar_abertura()
		"menu":
			_desenhar_menu()
		"painel":
			if mostrar_habilidades:
				_desenhar_habilidades()
			else:
				_desenhar_pausa()
		"derrota":
			_desenhar_derrota()
		"vitoria":
			_desenhar_vitoria()
		"aprendizado":
			_desenhar_aprendizado()
		"fases":
			_desenhar_fases()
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
	var opcoes := ["JOGAR", "HABILIDADES", "ESCOLHER FASE"]
	var y := size.y * 0.52
	for i in opcoes.size():
		_desenhar_botao(opcoes[i], y, i == opcao_menu, 156.0)
		y += 28.0

	_texto(Vector2(size.x * 0.5, size.y - 18),
			"ENTER  confirmar        ↑↓  escolher        TAB  habilidades", 9,
			Color(MARFIM, 0.6))


# -------------------------------------------------------------- painel

## PAUSA (E14): o menu que o jogador abre no meio da fase.
##
## Antes esta tela era só o painel de habilidades. Vira pausa porque o jogo
## tem fases longas: sem um caminho de saída, quem queria parar precisava
## fechar o jogo. As habilidades continuam aqui, como uma opção.
func _desenhar_pausa() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(NOITE, 0.78), true)

	_texto(Vector2(size.x * 0.5, 74), "PAUSA", 22, AMBAR)
	_texto(Vector2(size.x * 0.5, 92),
			"fase %d" % _fase_do_jogo(), 10, Color(MARFIM, 0.6))

	var opcoes := [["CONTINUAR", "volta para onde parou"],
			["HABILIDADES", "o que Luma já sabe fazer"],
			["ESCOLHER FASE", "ir direto a outra fase"],
			["MENU PRINCIPAL", "sair e recomeçar a fase"]]
	var y := size.y * 0.42
	for i in opcoes.size():
		var sel: bool = i == opcao_pausa
		if sel:
			# a barra de destaque é o que diz onde o Enter vai cair
			draw_rect(Rect2(size.x * 0.5 - 100, y - 13, 200, 26),
					Color(AMBAR, 0.16), true)
			draw_rect(Rect2(size.x * 0.5 - 100, y - 13, 200, 26),
					Color(AMBAR, 0.65), false, 1.0)
		_texto(Vector2(size.x * 0.5, y - 4), opcoes[i][0], 12,
				MARFIM if sel else Color(MARFIM, 0.55))
		_texto(Vector2(size.x * 0.5, y + 7), opcoes[i][1], 8,
				Color(MARFIM, 0.45))
		y += 30.0

	_texto(Vector2(size.x * 0.5, size.y - 20),
			"↑↓  escolher        ENTER  confirmar        ESC/TAB  continuar", 9,
			Color(MARFIM, 0.55))


func _fase_do_jogo() -> int:
	var p := get_tree().root.get_node_or_null("Progressao")
	return int(p.fase_atual) if p else 1


func _desenhar_habilidades() -> void:
	# A seção 4.4 pede painel escurecido sobre o jogo.
	draw_rect(Rect2(Vector2.ZERO, size), Color(NOITE, 0.90), true)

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

## Tela de aprendizado (E13): a imagem da memória + o aviso de desbloqueio.
##
## Duas metades, de propósito: em cima a CENA (o que Luma viveu), embaixo o
## que mudou no jogo. Uma sem a outra falha — só a cena é bonita e inútil,
## só o aviso é burocrático.
## Escolha de fase (E13c): três cartões, um por fase.
##
## Por que cartões e não uma lista de texto: a fase precisa ser reconhecida
## pela imagem antes de ser lida — quem está testando quer achar "o do lago"
## e não lembrar que é a terceira. Cada cartão desenha um resumo do cenário.
func _desenhar_fases() -> void:
	_ceu(NOITE)
	_texto(Vector2(size.x * 0.5, 34), "ESCOLHA A FASE", 18, AMBAR)
	_texto(Vector2(size.x * 0.5, 50),
			"você entra direto, com as habilidades que a fase precisa", 9,
			Color(MARFIM, 0.6))

	var largura := 168.0
	var altura := 132.0
	var espaco := 14.0
	var total := 3 * largura + 2 * espaco
	var x0 := (size.x - total) * 0.5
	var y0 := 74.0

	for i in 3:
		var x: float = x0 + i * (largura + espaco)
		var r := Rect2(x, y0, largura, altura)
		var sel: bool = i == fase_escolhida
		_cartao_fase(r, i + 1, sel)

	_texto(Vector2(size.x * 0.5, y0 + altura + 26),
			"ENTER  jogar esta fase        ESC  voltar ao menu", 9,
			Color(MARFIM, 0.6))


func _cartao_fase(r: Rect2, numero: int, selecionado: bool) -> void:
	var dados := _dados_fase(numero)

	# fundo
	draw_rect(r, Color(NOITE.lightened(0.06), 0.92), true)
	if selecionado:
		var pulso: float = 0.55 + 0.45 * sin(tempo * 3.0)
		draw_rect(r, Color(AMBAR, 0.55 + 0.35 * pulso), false, 2.0)
	else:
		draw_rect(r, Color(MARFIM, 0.18), false, 1.0)

	# miniatura do cenário dentro do cartão
	var mini := Rect2(r.position + Vector2(8, 8), Vector2(r.size.x - 16, 62))
	_miniatura_cenario(mini, numero, dados)

	# número e nome
	_texto(Vector2(r.position.x + r.size.x * 0.5, r.position.y + 84),
			"FASE %d" % numero, 11, AMBAR if selecionado else Color(MARFIM, 0.7))
	_texto(Vector2(r.position.x + r.size.x * 0.5, r.position.y + 98),
			dados["nome"], 10, MARFIM)
	_texto(Vector2(r.position.x + r.size.x * 0.5, r.position.y + 112),
			dados["resumo"], 8, Color(MARFIM, 0.55))
	if selecionado:
		_texto(Vector2(r.position.x + r.size.x * 0.5, r.position.y + 124),
				"▶", 9, AMBAR)


func _dados_fase(n: int) -> Dictionary:
	match n:
		1:
			return {"nome": "MARGENS DO RIO", "resumo": "nado • peixe • piranhas",
					"cor": AGUA, "tema": "rio"}
		2:
			return {"nome": "GALHOS E MATA", "resumo": "esquiva • ariranhas • Sucuri",
					"cor": FOLHA, "tema": "mata"}
		_:
			return {"nome": "O GRANDE LAGO", "resumo": "raízes • Colosso",
					"cor": CORAL, "tema": "lagoo"}


## Miniatura: um resumo desenhado do cenário de cada fase.
func _miniatura_cenario(r: Rect2, numero: int, dados: Dictionary) -> void:
	draw_rect(r, Color(dados["cor"], 0.28), true)
	var c: Vector2 = r.position + r.size * 0.5
	match numero:
		1:
			# faixas de água e margem
			draw_rect(Rect2(r.position.x, r.position.y + 14, r.size.x, 12), Color(AGUA, 0.9), true)
			draw_rect(Rect2(r.position.x, r.position.y + 32, r.size.x, 10), Color(AGUA, 0.6), true)
			draw_circle(c + Vector2(-34, 4), 3.0, AMBAR)
			draw_circle(c + Vector2(30, 10), 2.0, Color("#2F4F52"))
		2:
			# troncos e mata
			for i in 5:
				var x: float = r.position.x + 12 + i * 28
				draw_rect(Rect2(x, r.position.y + 8, 6, r.size.y - 16),
						Color("#4E3E2E", 0.9), true)
				draw_circle(Vector2(x + 3, r.position.y + 12), 9.0, Color(FOLHA, 0.45))
			draw_circle(c + Vector2(20, 8), 3.0, MARFIM)
		3:
			# lago com raízes atravessando
			draw_rect(Rect2(r.position.x + 6, r.position.y + 6, r.size.x - 12, r.size.y - 12),
					Color(AGUA, 0.85), true)
			for i in 4:
				var rr: float = 10.0 + fmod(tempo * 8.0 + i * 9.0, 26.0)
				draw_arc(c, rr, 0, TAU, 20, Color(FOLHA, (1.0 - rr / 30.0) * 0.5), 1.0, true)
			draw_rect(Rect2(r.position.x + 14, r.position.y + 10, 22, 6),
					Color("#6B5D45"), true)
			draw_rect(Rect2(r.position.x + 62, r.position.y + 34, 24, 6),
					Color("#6B5D45"), true)
			draw_circle(c + Vector2(-26, 16), 4.0, CORAL)


func _desenhar_aprendizado() -> void:
	var size := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, size), Color(NOITE, 0.94))

	var dados := _dados_hab(habilidade)

	# --- cena da memória
	var centro := Vector2(size.x * 0.5, size.y * 0.30)
	_desenhar_cena_aprendizado(habilidade, centro)

	# --- texto
	_texto(Vector2(size.x * 0.5, size.y * 0.52), dados["titulo"], 13, AMBAR)
	_texto(Vector2(size.x * 0.5, size.y * 0.52 + 18), dados["frase"], 9,
			Color(MARFIM, 0.85))

	# --- o aviso de desbloqueio
	var y := size.y * 0.68
	draw_rect(Rect2(size.x * 0.5 - 130, y - 12, 260, 24), Color(AGUA, 0.35), true)
	draw_rect(Rect2(size.x * 0.5 - 130, y - 12, 260, 24), FOLHA, false, 1.0)
	_texto(Vector2(size.x * 0.5, y - 4), "HABILIDADE DESBLOQUEADA", 9, FOLHA)
	_texto(Vector2(size.x * 0.5, y + 8), dados["nome"].to_upper(), 11, MARFIM)

	_texto(Vector2(size.x * 0.5, size.y - 22), dados["dica"], 8,
			Color(MARFIM, 0.6))

	var brilho: float = 0.5 + 0.5 * sin(tempo * 2.2)
	_texto(Vector2(size.x * 0.5, size.y - 10), "ENTER  continuar", 9,
			Color(MARFIM, 0.4 + 0.4 * brilho))


func _dados_hab(id: String) -> Dictionary:
	match id:
		"nado":
			return {
				"nome": "Nado",
				"titulo": "A LAGOA ENSINA",
				"frase": "Luma lembra da mãe atravessando o igarapé cheio, "
						+ "sem medo. A água deixa de ser parede.",
				"dica": "Segure o movimento na água. Nadar custa fôlego.",
			}
		"esquiva":
			return {
				"nome": "Esquiva",
				"titulo": "A PEDRA DA MÃE",
				"frase": "A pedra tem o formato da cabeça dela. Luma lembra: "
						+ "o corpo desvia antes da cabeça decidir.",
				"dica": "ESPAÇO esquiva. Custa fôlego e dá invencibilidade breve.",
			}
		"camuflagem":
			return {
				"nome": "Camuflagem",
				"titulo": "O MATO ESCONDE",
				"frase": "Luma aprende a ficar imóvel entre as folhas altas.",
				"dica": "Q camufla na vegetação alta. Atacar revela.",
			}
		_:
			return {"nome": id.capitalize(), "titulo": "APRENDIZADO",
					"frase": "", "dica": ""}


## A cena em si — desenhada, não uma imagem pronta.
##
## Por que desenhar: a arte final ainda não existe, e uma cena desenhada com
## a paleta do jogo é coerente com as outras telas. Quando a ilustração
## chegar, cada bloco vira um Sprite2D e o texto continua igual.
func _desenhar_cena_aprendizado(id: String, c: Vector2) -> void:
	var pulso: float = 0.5 + 0.5 * sin(tempo * 1.8)
	match id:
		"nado":
			# a lagoa e a onça dentro dela, com ondulações
			draw_circle(c + Vector2(0, 10), 40, Color(AGUA, 0.85))
			draw_arc(c + Vector2(0, 10), 40, 0, TAU, 40, Color(FOLHA, 0.6), 1.5, true)
			for i in 3:
				var r: float = 14.0 + fmod(tempo * 12.0 + i * 12.0, 28.0)
				draw_arc(c + Vector2(0, 10), r, 0, TAU, 32,
						Color(FOLHA, (1.0 - r / 44.0) * 0.5), 1.2, true)
			# Luma de perfil, baixa na água
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-24, 6), c + Vector2(-10, -4), c + Vector2(16, -2),
				c + Vector2(24, 4), c + Vector2(10, 12), c + Vector2(-14, 12)
			]), AMBAR)
			draw_circle(c + Vector2(18, 0), 6, AMBAR)
			draw_circle(c + Vector2(20, -1), 1.4, NOITE)
			# cabeça deitada na água
			draw_line(c + Vector2(20, 4), c + Vector2(30, 4), Color(MARFIM, 0.8), 1.5, true)
			# reflexo da lua/da luz
			draw_circle(c + Vector2(-14, -22), 5, Color(MARFIM, 0.55 + 0.2 * pulso))
		"esquiva":
			# feixe de luz e a pedra com a cabeça
			for i in 6:
				var w: float = 16.0 + i * 7.0
				draw_line(c + Vector2(-w, -52), c + Vector2(-w * 0.4, 4),
						Color(AMBAR, 0.04 + 0.025 * i), 4.0, true)
				draw_line(c + Vector2(w, -52), c + Vector2(w * 0.4, 4),
						Color(AMBAR, 0.04 + 0.025 * i), 4.0, true)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-30, 26), c + Vector2(-34, -2), c + Vector2(-22, -16),
				c + Vector2(-15, -3), c + Vector2(15, -3), c + Vector2(22, -16),
				c + Vector2(34, -2), c + Vector2(30, 26)
			]), Color("#3E4A48"))
			draw_circle(c + Vector2(-10, 6), 2.6, NOITE)
			draw_circle(c + Vector2(10, 6), 2.6, NOITE)
			for i in 12:
				var a: float = TAU * float(i) / 12.0
				var p: Vector2 = c + Vector2(cos(a) * 40.0, sin(a) * 26.0 + 20.0)
				draw_colored_polygon(PackedVector2Array([
					p, p + Vector2(-3, -11), p + Vector2(3, -10)
				]), Color(FOLHA, 0.5))
		_:
			draw_circle(c, 30, Color(AGUA, 0.6))
			draw_arc(c, 42, 0, TAU, 32, Color(AMBAR, 0.5 + 0.3 * pulso), 2.0, true)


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
