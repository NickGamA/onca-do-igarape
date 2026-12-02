extends CanvasLayer
## HUD — controlador (E02)
##
## Este nó só escuta os sinais dos vitais e repassa para o nó de desenho.
## A separação existe porque CanvasLayer não tem _draw(): ele organiza camadas,
## não pinta. Quem pinta é o Control filho (hud_desenho.gd).

@export var no_principal: NodePath

var _desenho: Control


func _ready() -> void:
	layer = 10
	_desenho = get_node_or_null("Desenho")

	var alvo := get_node_or_null(no_principal)
	if alvo == null:
		push_warning("HUD: nó principal não encontrado em %s" % no_principal)
		return

	var vitais := alvo.get_node_or_null("Player/Vitals")
	if vitais == null:
		push_warning("HUD: Player/Vitals não encontrado")
		return

	vitais.vida_alterada.connect(_ao_vida)
	vitais.folego_alterado.connect(_ao_folego)
	vitais.emitir_tudo.call_deferred()


func _ao_vida(_atual: int, _maxima: int) -> void:
	_repassar()


func _ao_folego(_atual: float, _maxima: float) -> void:
	_repassar()


func _repassar() -> void:
	if _desenho == null:
		return
	var alvo := get_node_or_null(no_principal)
	if alvo == null:
		return
	var vitais := alvo.get_node_or_null("Player/Vitals")
	if vitais == null:
		return
	_desenho.atualizar(vitais.vida, vitais.vida_maxima, vitais.folego, vitais.folego_maximo)
