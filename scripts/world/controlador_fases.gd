extends Node2D
## Controlador das fases (E13)
##
## Um nível por fase, todos montados sob este nó, e só UM ativo. Trocar de
## fase é ligar um e desligar os outros — não recriar a cena. Recriar perderia
## a progressão e obrigaria a reconstruir o mapa a cada passo.
##
## Escuta a progressão: quando ela muda de fase, o mundo muda junto. Assim a
## regra de "qual fase estou" mora num lugar só.

var _fases: Dictionary = {}


func _ready() -> void:
	var container := get_parent().get_node_or_null("Fases") if get_parent() else null
	var fonte: Node = container if container else self
	for filho in fonte.get_children():
		if filho.name.begins_with("Fase"):
			var n: int = int(filho.name.substr(4))
			_fases[n] = filho
	var p := get_tree().root.get_node_or_null("Progressao")
	if p and p.has_signal("fase_alterada"):
		p.fase_alterada.connect(_ao_mudar_fase)
		_ao_mudar_fase(p.fase_atual)
	else:
		_ao_mudar_fase(1)


func _ao_mudar_fase(numero: int) -> void:
	for n in _fases:
		var f: Node = _fases[n]
		var ativa: bool = n == numero
		f.visible = ativa
		f.process_mode = (Node.PROCESS_MODE_INHERIT if ativa
				else Node.PROCESS_MODE_DISABLED)
	# Monta a fase que acabou de ligar, se ela ainda não montou.
	#
	# Por que aqui e não no _ready de cada fase: o _ready roda ANTES de o
	# autoload Progressao existir em alguns modos (teste com -s), e a fase
	# desistia de montar para sempre. O Controlador só age quando a fase já
	# está ligada e a progressão já foi lida — que é o momento certo.
	if _fases.has(numero):
		var f: Node = _fases[numero]
		if f.has_method("montar") and not f.get("montada"):
			f.montar()


func fase_ativa() -> Node:
	var p := get_tree().root.get_node_or_null("Progressao")
	var n: int = p.fase_atual if p else 1
	return _fases.get(n, null)
