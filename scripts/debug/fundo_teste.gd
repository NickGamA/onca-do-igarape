extends ColorRect
## Fundo de teste da E01.
## Mantém um grid de referência discreto para você conferir visualmente
## que a resolução é 640x360 e que o filtro Nearest está ativo.
##
## Na E03 este nó é substituído pelo TileMapLayer do cenário real.

const COR_FUNDO := Color("#1E2B24")
const COR_GRADE := Color("#26362D")
const PASSO := 32


func _ready() -> void:
	color = COR_FUNDO
	queue_redraw()


func _draw() -> void:
	# Grade de 32 px = tamanho do tile do projeto (TDE1, seção 3.3).
	for x in range(0, 640, PASSO):
		draw_line(Vector2(x, 0), Vector2(x, 360), COR_GRADE, 1.0)
	for y in range(0, 360, PASSO):
		draw_line(Vector2(0, y), Vector2(640, y), COR_GRADE, 1.0)

	# Rótulo de conferência
	var fonte := ThemeDB.fallback_font
	draw_string(fonte, Vector2(12, 22), "E01 · Luma · WASD para andar",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#F4E8C9"))
