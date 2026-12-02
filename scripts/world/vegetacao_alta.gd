extends Area2D
## Vegetação alta (E06b)
##
## Zona onde Luma consegue se camuflar. Fora daqui, a habilidade não funciona.
##
## Por que essa restrição melhora o jogo em vez de limitar: sem ela, a
## camuflagem é um botão que sempre funciona — e o jogador nunca precisa ler o
## cenário, só apertar. Com ela, a vegetação passa a ser TERRENO TÁTICO: entrar
## e sair dela vira uma decisão de rota, e o inimigo ganha uma previsibilidade
## que o jogador pode usar.
##
## Isso também resolve um problema de coerência: uma onça que desaparece no
## meio da água ou da terra batida não faz sentido nenhum.

## Nome do grupo que a camuflagem consulta.
const GRUPO := "vegetacao_alta"

## Densidade visual, de 0 a 1. Só afeta o desenho — não muda a mecânica.
@export var densidade: float = 1.0

## Texturas de mato alto. Quatro variações que se alternam em xadrez — o
## suficiente para o campo não parecer papel de parede repetido.
@export var texturas: Array[Texture2D] = []

var _pulso: float = 0.0
const LADO := 32


func _ready() -> void:
	add_to_group(GRUPO)
	monitoring = true
	monitorable = false


## Verdadeiro se o corpo está dentro desta zona.
##
## Teste GEOMÉTRICO, não overlaps_body(). A Area2D só atualiza a lista de
## sobreposições depois do passo da física, então um corpo teleportado fica
## "fora" por um ou dois frames — e a camuflagem lê isso a cada frame, o que
## produziria um solavanco. Convertendo a posição global para o espaço local
## da zona, a resposta é imediata e independente do framerate.
func contem(corpo: Node) -> bool:
	if corpo == null or not is_inside_tree():
		return false
	var forma := _forma()
	if forma == null:
		return false
	var local := to_local((corpo as Node2D).global_position)
	var meia := forma.size * 0.5
	return absf(local.x) <= meia.x and absf(local.y) <= meia.y


func _forma() -> RectangleShape2D:
	for filho in get_children():
		if filho is CollisionShape2D and filho.shape is RectangleShape2D:
			return filho.shape
	return null


func _process(delta: float) -> void:
	_pulso += delta
	queue_redraw()


func _draw() -> void:
	# 1. O mato em si. É o que faz a zona ser lida como vegetação e não como
	#    uma caixa desenhada por cima do cenário.
	_desenhar_mato()

	# 2. Contorno tracejado: sinaliza "aqui vale camuflar" sem poluir o cenário.
	# A cor é a Folha Nova da paleta, a mesma que a camuflagem usa no sprite —
	# isso liga visualmente as duas coisas sem precisar escrever nada na tela.
	var forma := _forma()
	if forma == null:
		return

	var meia := forma.size * 0.5
	var cor := Color("#63B39A")
	var segmentos := 26
	var total := segmentos * 4

	# Perímetro tracejado com uma "corrente" que anda devagar. O movimento
	# discreto é o que diferencia "área de habilidade" de "área de dano":
	# zona hostil pulsa rápido, zona amiga flui.
	for i in total:
		if i % 2 != 0:
			continue
		var t0 := float(i) / float(total)
		var t1 := float(i + 1) / float(total)
		var p0 := _no_perimetro(t0, meia)
		var p1 := _no_perimetro(t1, meia)
		var brilho := 0.22 + 0.16 * sin(_pulso * 1.6 - t0 * TAU)
		draw_line(p0, p1, Color(cor, brilho * densidade), 1.0, true)

	# Cantos em L, mais firmes: dão forma à zona.
	var c := Color(cor, 0.42 * densidade)
	var m := 5.0
	for sinal_x in [-1.0, 1.0]:
		for sinal_y in [-1.0, 1.0]:
			var cx: float = sinal_x * meia.x
			var cy: float = sinal_y * meia.y
			draw_line(Vector2(cx, cy), Vector2(cx - sinal_x * m, cy), c, 1.5, true)
			draw_line(Vector2(cx, cy), Vector2(cx, cy - sinal_y * m), c, 1.5, true)


## Pinta o retângulo da zona com as variações de mato, em xadrez.
func _desenhar_mato() -> void:
	if texturas.is_empty():
		return
	var forma := _forma()
	if forma == null:
		return

	var meia := forma.size * 0.5
	var colunas := int(ceil(forma.size.x / float(LADO)))
	var linhas := int(ceil(forma.size.y / float(LADO)))
	var inicio := -meia

	for l in linhas:
		for c in colunas:
			# Alterna em xadrez e usa a posição global para que duas zonas
			# vizinhas não repitam exatamente o mesmo padrão.
			var indice := (c + l * 2 + int(global_position.x) / LADO) % texturas.size()
			var tex := texturas[indice]
			if tex == null:
				continue
			var destino := Rect2(inicio + Vector2(c * LADO, l * LADO), Vector2(LADO, LADO))
			var alfa := clampf(densidade, 0.0, 1.0)
			draw_texture_rect(tex, destino, false, Color(1, 1, 1, alfa))


func _no_perimetro(t: float, meia: Vector2) -> Vector2:
	# percorre o retângulo em sentido horário a partir do canto superior esquerdo
	var lados := [2.0 * meia.x, 2.0 * meia.y, 2.0 * meia.x, 2.0 * meia.y]
	var total := 4.0 * (meia.x + meia.y)
	var d := t * total
	if d < lados[0]:
		return Vector2(-meia.x + d, -meia.y)
	d -= lados[0]
	if d < lados[1]:
		return Vector2(meia.x, -meia.y + d)
	d -= lados[1]
	if d < lados[2]:
		return Vector2(meia.x - d, meia.y)
	d -= lados[2]
	return Vector2(-meia.x, meia.y - d)
