extends Node2D
## Gerenciador da sala (E02)
##
## A câmera do Player ganha limites a partir da área navegável da sala, em vez
## de valores fixos no .tscn. Assim, quando o cenário real chegar na E03, basta
## ajustar os dois vetores exportados aqui — nenhum número de câmera muda.

@export var area_tamanho: Vector2 = Vector2(960, 540)
## Canto superior esquerdo da área navegável, em coordenadas de mundo.
@export var area_origem: Vector2 = Vector2(-160, -80)

@onready var _camera: Camera2D = get_node_or_null("Player/Camera2D")


func _ready() -> void:
	if _camera == null:
		push_warning("Sala: nenhuma Camera2D encontrada em Player/Camera2D")
		return
	aplicar_limites()


func aplicar_limites() -> void:
	if _camera == null:
		return
	_camera.limit_left = int(area_origem.x)
	_camera.limit_top = int(area_origem.y)
	_camera.limit_right = int(area_origem.x + area_tamanho.x)
	_camera.limit_bottom = int(area_origem.y + area_tamanho.y)
	_camera.limit_smoothed = true
