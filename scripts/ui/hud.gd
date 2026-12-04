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

	_conectar_chefe(alvo)


## O chefe pode não existir (ou ser instanciado depois). Tenta agora e, se
## não houver, espera o grupo aparecer em vez de falhar em silêncio.
func _conectar_chefe(alvo: Node) -> void:
	var chefe := alvo.get_node_or_null("Sucuri")
	if chefe == null:
		var lista := get_tree().get_nodes_in_group("chefe")
		if not lista.is_empty():
			chefe = lista[0]
	if chefe == null:
		return

	_desenho.chefe_visivel = true
	_desenho.chefe_nome = "SUCURI TERRITORIAL"
	_desenho.chefe_fracao = chefe.fracao_vida()
	_desenho.chefe_fase = _nome_fase_legivel(chefe.fase)
	_desenho.queue_redraw()

	chefe.vida_alterada.connect(func(_a, _m):
		_desenho.chefe_fracao = chefe.fracao_vida()
		_desenho.queue_redraw())
	chefe.fase_alterada.connect(func(nome):
		_desenho.chefe_fase = _nome_fase_legivel(chefe.fase, nome)
		_desenho.chefe_vulneravel = chefe.janela_aberta
		_desenho.queue_redraw())
	chefe.morreu.connect(func():
		_desenho.chefe_visivel = false
		_desenho.queue_redraw())


func _nome_fase_legivel(fase: int, nome: String = "") -> String:
	match fase:
		0: return "observando"
		1: return "ATACANDO"
		2: return "bote"
		3: return "VULNERÁVEL"
		_: return ""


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
