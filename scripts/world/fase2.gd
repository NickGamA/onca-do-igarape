extends Node2D
## Fase 2 — Galhos e mata (E13)
##
## Área maior que a fase 1 e com um córrego estreito de atravessar. Três
## ensinamentos:
##
##   1. A ESQUIVA É CONQUISTADA AQUI. A pedra com a cabeça da mãe fica
##      escondida entre a vegetação densa e só aparece com o Faro. Chegar
##      nela sem atravessar as ariranhas é o desafio.
##   2. O BANDO NÃO SE MATA. Capivaras fogem e não dão nada; ariranhas
##      atacam em grupo. Mordida não resolve a fase — leitura do terreno sim.
##   3. A SUCURI É O PORTÃO. Só depois da esquiva ela aparece, e derrotá-la
##      é o que libera o lago do Colosso.

signal marcada(no: Node2D)
signal sucuri_derrotada

const LADO := 32
var _nos: Array[Node] = []
## Já montou alguma vez? O Controlador usa para não montar duas vezes.
var montada: bool = false
## Onde Luma nasce nesta fase. O menu usa isto ao recomeçar, para ela não
## voltar no lugar exato onde o jogador parou.
var ponto_inicial: Vector2 = Vector2.ZERO
var _sucuri: Node = null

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
	if ativa != 2:
		return
	montar()


func montar() -> void:
	montada = true
	var raiz: Node = get_parent().get_parent() if get_parent() else self
	var tm := raiz.get_node_or_null("TileMapLayer") as TileMapLayer
	var mundo := raiz.get_node_or_null("Mundo")
	if mundo and mundo.has_method("montar"):
		mundo.montar(2, tm)

	_limpar()
	_desligar_chefes(raiz)
	_posicionar(raiz, Vector2(3 * LADO + 16, 4 * LADO + 16))

	# A Sucuri é o chefe DESTA fase e aparece sempre.
	#
	# Antes ela só era ligada no desbloqueio da esquiva. Funcionava para quem
	# vinha jogando do início, e falhava em todo o resto: quem entrava pela
	# escolha de fase ou já tinha a esquiva nunca via a Sucuri. Um chefe da
	# fase 2 não pode depender de uma condição que a fase não controla.
	_ligar_sucuri(raiz)

	# --- pedra da mãe: a esquiva (canto nordeste, entre a mata)
	var pedra := _marca(Vector2(25 * LADO, 2 * LADO + 16), "esquiva", "pedra")
	pedra.ativada.connect(_ao_desbloquear)

	# --- bando
	for pos in [Vector2(9 * LADO, 4 * LADO), Vector2(11 * LADO, 5 * LADO),
			Vector2(10 * LADO, 6 * LADO)]:
		_criar("res://scripts/actors/capivara.gd", pos)
	for pos in [Vector2(18 * LADO, 9 * LADO), Vector2(21 * LADO, 13 * LADO),
			Vector2(14 * LADO, 14 * LADO)]:
		_criar("res://scripts/actors/ariranha.gd", pos)

	# --- rastros que levam à pedra
	_criar_rastro(Vector2(20 * LADO, 4 * LADO), 0)
	_criar_rastro(Vector2(23 * LADO, 3 * LADO), 1)

	print("Fase 2 montada")


func _ligar_sucuri(raiz_ou_nulo: Node = null) -> void:
	var raiz: Node = raiz_ou_nulo
	if raiz == null:
		raiz = get_parent().get_parent() if get_parent() else self
	var s := raiz.get_node_or_null("Sucuri")
	if s == null:
		return
	s.visible = true
	s.process_mode = Node.PROCESS_MODE_INHERIT
	s.global_position = Vector2(26 * LADO, 15 * LADO)
	if s.has_signal("morreu") and not s.morreu.is_connected(_ao_morrer_sucuri):
		s.morreu.connect(_ao_morrer_sucuri)
	_sucuri = s
	print("Sucuri desperta")


func _ao_morrer_sucuri() -> void:
	sucuri_derrotada.emit()


func _ao_desbloquear(habilidade: String) -> void:
	var ger := _achar_gerenciador()
	if ger and ger.has_method("mostrar_aprendizado"):
		ger.mostrar_aprendizado(habilidade)
	else:
		var p := _p()
		if p:
			p.desbloquear(habilidade)
	# Não liga mais a Sucuri: ela já está na fase desde o início.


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


func _limpar() -> void:
	for n in _nos:
		if is_instance_valid(n):
			n.queue_free()
	_nos.clear()


## Na fase 2 só a Sucuri existe. O Colosso é da fase 3.
func _desligar_chefes(raiz: Node) -> void:
	var c := raiz.get_node_or_null("Colosso")
	if c:
		c.visible = false
		c.set_process_mode(Node.PROCESS_MODE_DISABLED)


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


func _marca(pos: Vector2, hab: String, visual: String) -> Node2D:
	var n := Node2D.new()
	n.set_script(load("res://scripts/world/marca_desbloqueio.gd"))
	n.position = pos
	n.set("habilidade", hab)
	n.set("tipo_visual", visual)
	add_child(n)
	_nos.append(n)
	marcada.emit(n)
	return n


## Os inimigos são filhos da FASE, não do Main: assim desligar a fase desliga
## o bando junto, e trocar de fase não deixa capivara da fase 2 solta na 3.
func _criar(script_path: String, pos: Vector2) -> Node2D:
	var n := CharacterBody2D.new()
	n.set_script(load(script_path))
	n.position = pos
	var col := CollisionShape2D.new()
	var forma := CircleShape2D.new()
	forma.radius = 11.0
	col.shape = forma
	n.add_child(col)
	add_child(n)
	n.position = pos
	_nos.append(n)
	return n


func _criar_rastro(pos: Vector2, tipo: int) -> Node2D:
	var n := Node2D.new()
	n.set_script(load("res://scripts/world/rastro.gd"))
	n.position = pos
	n.set("tipo", tipo)
	add_child(n)
	_nos.append(n)
	return n
