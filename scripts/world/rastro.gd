extends Node2D
## Rastro — marca sensorial no chão (E04)
##
## É a mecânica de assinatura do TDE1: ao ficar imóvel por 2 segundos, Luma
## enxerga pegadas e marcas que estão invisíveis o resto do tempo.
##
## A marca existe sempre; o que muda é se ela está REVELADA. Isso é diferente
## de criar e destruir: o custo é o mesmo e o jogador aprende que o mundo tem
## informação escondida, não que o jogo cria coisas.
##
## Sem arte: desenhado com draw_* na cor âmbar da paleta. Quando a arte final
## chegar, cada tipo vira um Sprite2D — o resto do código não muda.

enum Tipo { PEGADA, MARCA_GARRA, CARCACA }

@export var tipo: Tipo = Tipo.PEGADA
## Curva de revelação: sobe rápido ao ativar, desce devagar ao desligar.
@export var tempo_revelar: float = 0.18

const AMBAR := Color("#E9B96E")
const MARFIM := Color("#F4E8C9")

var revelado: bool = false

var _intensidade: float = 0.0
var _alvo: float = 0.0


func _ready() -> void:
	# Marca começa invisível — é isso que faz o Rastro valer a pena.
	modulate.a = 0.0
	add_to_group("rastro")


func definir_revelado(valor: bool) -> void:
	revelado = valor
	_alvo = 1.0 if valor else 0.0


func _process(delta: float) -> void:
	if is_equal_approx(_intensidade, _alvo):
		return
	_intensidade = move_toward(_intensidade, _alvo, delta / maxf(tempo_revelar, 0.01))
	modulate.a = _intensidade
	queue_redraw()


func _draw() -> void:
	# Leve pulsação para a marca "respirar" enquanto está revelada.
	var pulso := 1.0
	if revelado:
		pulso = 1.0 + 0.06 * sin(Time.get_ticks_msec() / 220.0)
		queue_redraw()

	match tipo:
		Tipo.PEGADA:
			_desenhar_pegada(pulso)
		Tipo.MARCA_GARRA:
			_desenhar_garra(pulso)
		Tipo.CARCACA:
			_desenhar_carcaca(pulso)


## Pegada de três dedos, orientada para cima.
func _desenhar_pegada(escala: float) -> void:
	var pontos := PackedVector2Array([
		Vector2(0, -4) * escala, Vector2(4, 0) * escala,
		Vector2(2, 5) * escala, Vector2(-2, 5) * escala,
		Vector2(-4, 0) * escala,
	])
	var fechado := pontos.duplicate()
	fechado.append(pontos[0])

	draw_colored_polygon(pontos, Color(AMBAR, 0.82))
	draw_polyline(fechado, Color(MARFIM, 0.55), 1.0, true)

	# dedos
	for i in 3:
		var ang := -0.9 + float(i) * 0.9
		draw_circle(Vector2(sin(ang), -cos(ang)) * 6.0 * escala, 1.2, Color(AMBAR, 0.9))


## Três riscos paralelos, como marca de garra em tronco.
func _desenhar_garra(escala: float) -> void:
	for i in 3:
		var x := (-4.0 + float(i) * 4.0) * escala
		draw_line(Vector2(x, -5) * escala, Vector2(x + 2, 6) * escala,
				Color(AMBAR, 0.85), 1.5, true)


## Silhueta de carcaça: contorno irregular com costelas sugeridas.
func _desenhar_carcaca(escala: float) -> void:
	var c := Color(AMBAR, 0.5)
	draw_arc(Vector2.ZERO, 7.0 * escala, 0.0, TAU, 18, c, 1.5, true)
	for i in 3:
		var y := (-3.0 + float(i) * 3.0) * escala
		draw_line(Vector2(-4, y) * escala, Vector2(4, y) * escala, Color(AMBAR, 0.7), 1.0, true)
