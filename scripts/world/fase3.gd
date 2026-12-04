extends Node2D
## Fase 3 — O grande lago do Colosso (E13)
##
## O lago central é água profunda. Luma só atravessa NADANDO, demorada e
## exposta; as RAÍZES são o caminho rápido. Duas informações tornam o mapa
## uma decisão: nadar é lento, andar na raiz é rápido mas estreito.
##
## A mecânica que define o chefe: ele SE ESCONDE na água profunda e ataca de
## onde não dá para ver. Uma sombra na água entrega o lugar um instante antes
## — é a única leitura possível, e é o que faz a luta ser de atenção e não de
## reflexo.
##
## Raízes quebram: o ataque de área do Colosso destrói a raiz em que você
## está. Depois de quebrada, ela não volta durante a luta; a passagem fica
## mais longa, não impossível.

signal marcada(no: Node2D)

const LADO := 32
var _nos: Array[Node] = []
## Já montou alguma vez? O Controlador usa para não montar duas vezes.
var montada: bool = false
## Onde Luma nasce nesta fase. O menu usa isto ao recomeçar, para ela não
## voltar no lugar exato onde o jogador parou.
var ponto_inicial: Vector2 = Vector2.ZERO
var _raizes: Array[Dictionary] = []
var _colosso: Node = null

@export var tilemap_path: NodePath = ^"../../TileMapLayer"


func _ready() -> void:
	# O Controlador monta a fase ativa durante o _ready dele, quando a árvore
	# ainda está sendo construída — add_child direto falha com "Parent node is
	# busy setting up children". Adiar um frame resolve e não muda nada.
	_aplicar.call_deferred()


## Só a fase ATIVA monta. O Controlador é quem liga a certa; se todas
## montassem, os peixes e cardumes das três ficariam vivos ao mesmo tempo e a
## fase 1 nasceria com ariranhas da fase 2.
func _aplicar() -> void:
	if not is_inside_tree():
		return
	var p := get_tree().root.get_node_or_null("Progressao")
	var ativa: int = p.fase_atual if p else 1
	if ativa != 3:
		return
	montar()


func montar() -> void:
	montada = true
	var raiz: Node = get_parent().get_parent() if get_parent() else self
	var tm := raiz.get_node_or_null("TileMapLayer") as TileMapLayer
	var mundo := raiz.get_node_or_null("Mundo")
	if mundo and mundo.has_method("montar"):
		mundo.montar(3, tm)

	_limpar()
	_posicionar(raiz, Vector2(3 * LADO + 16, 4 * LADO + 16))
	_registrar_raizes()
	_desligar_da_fase_2(raiz)
	_ligar_colosso(raiz)
	print("Fase 3 montada com %d raizes" % _raizes.size())


## Toda célula 'R' do mapa vira uma raiz quebrável.
func _registrar_raizes() -> void:
	var mundo := get_parent().get_parent().get_node_or_null("Mundo")
	if mundo == null or not mundo.has_method("mapa_de"):
		return
	var mapa: PackedStringArray = mundo.mapa_de(3)
	for y in mapa.size():
		for x in mapa[y].length():
			if mapa[y][x] == "R":
				_raizes.append({
					"tile": Vector2i(x, y),
					"pos": Vector2(x * LADO + LADO * 0.5, y * LADO + LADO * 0.5),
					"inteira": true,
				})


## Desliga o que pertence à fase 2.
##
## Cada fase liga o que é dela, mas precisa APAGAR o que a anterior deixou:
## a Sucuri derrotada (ou não) continuava visível e processando no lago, e o
## jogador encontrava dois chefes na mesma cena.
## O chefe final caiu: a fase está vencida.
func _ao_morrer_colosso() -> void:
	var ger := _achar_gerenciador()
	var p := _p()
	if p:
		p.concluir_fase()
	if ger and ger.has_method("vencer"):
		# espera o corpo sumir antes de cortar para os créditos
		await get_tree().create_timer(2.2).timeout
		ger.vencer()


func _achar_gerenciador() -> Node:
	var atual: Node = self
	while atual != null:
		var g := atual.get_node_or_null("Gerenciador")
		if g != null:
			return g
		atual = atual.get_parent()
	return null


func _p() -> Node:
	return get_tree().root.get_node_or_null("Progressao")


func _desligar_da_fase_2(raiz: Node) -> void:
	var suc := raiz.get_node_or_null("Sucuri")
	if suc:
		suc.visible = false
		suc.set_process_mode(Node.PROCESS_MODE_DISABLED)
	for grupo in ["capivara", "ariranha"]:
		for n in get_tree().get_nodes_in_group(grupo):
			if is_instance_valid(n):
				n.queue_free()


func _ligar_colosso(raiz: Node) -> void:
	_colosso = raiz.get_node_or_null("Colosso")
	if _colosso == null:
		return
	_colosso.visible = true
	_colosso.set_process_mode(Node.PROCESS_MODE_INHERIT)
	_colosso.global_position = Vector2(16 * LADO, 9 * LADO)

	# A vitória acontece quando ELE cai. Antes ninguém ligava este sinal: o
	# Colosso morria, a tela de vitória existia, e as duas coisas nunca se
	# encontravam — o jogador matava o chefe e o jogo continuava parado.
	if _colosso.has_signal("morreu") and not _colosso.morreu.is_connected(_ao_morrer_colosso):
		_colosso.morreu.connect(_ao_morrer_colosso)
	# o chefe passa a avisar quando usa ataque de área
	if _colosso.has_signal("ataque_conectou") and \
			not _colosso.ataque_conectou.is_connected(_ao_ataque_de_area):
		_colosso.ataque_conectou.connect(_ao_ataque_de_area)
	print("Colosso acordou no lago")


## Quebra a raiz mais próxima do centro do golpe.
##
## Só quebra raiz em que Luma NÃO está de pé no instante do golpe: destruir o
## chão sob os pés da jogadora seria morte sem defesa. Quebrar a raiz ao lado
## é ameaça; quebrar debaixo dela é injustiça.
func _ao_ataque_de_area(_ataque: String) -> void:
	var raiz := get_parent().get_parent().get_node_or_null("Player")
	if raiz == null or _colosso == null:
		return
	for r in _raizes:
		if not r["inteira"]:
			continue
		var d: float = r["pos"].distance_to(_colosso.global_position)
		if d > 74.0:
			continue
		if r["pos"].distance_to(raiz.global_position) < 26.0:
			continue   # Luma está em cima: não quebra
		r["inteira"] = false
		_marcar_raiz(r["tile"])
		queue_redraw()
		return


func _marcar_raiz(tile: Vector2i) -> void:
	var raiz: Node = get_parent().get_parent() if get_parent() else self
	var tm := raiz.get_node_or_null("TileMapLayer") as TileMapLayer
	if tm:
		tm.erase_cell(tile)


func raizes_inteiras() -> int:
	var n := 0
	for r in _raizes:
		if r["inteira"]:
			n += 1
	return n


func _limpar() -> void:
	for n in _nos:
		if is_instance_valid(n):
			n.queue_free()
	_nos.clear()
	_raizes.clear()


func _posicionar(raiz: Node, pos: Vector2) -> void:
	ponto_inicial = pos
	var pl := raiz.get_node_or_null("Player")
	if pl:
		pl.global_position = pos
		var vit := pl.get_node_or_null("Vitals")
		if vit:
			vit.vida = vit.vida_maxima
			vit.folego = vit.folego_maximo
			vit.emitir_tudo()
