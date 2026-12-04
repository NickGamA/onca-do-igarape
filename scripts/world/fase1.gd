extends Node2D
## Fase 1 — As margens do rio (E13)
##
## Onde o jogo começa de verdade. Três ensinamentos, nesta ordem:
##
##   1. O FARO É A CHAVE. As marcas só aparecem parando 2 s. Nada aqui pode
##      ser resolvido andando — é preciso parar e olhar.
##   2. NEM TODO PERIGO SE MATA. O peixe elétrico e o cardume de piranhas não
##      têm vida. Mordê-los não resolve; a resposta é desviar e correr.
##   3. A ÁGUA É UM LIMITE. Sem o nado, a água funda recusa a entrada. O
##      jogador bate na parede ANTES de saber que existe habilidade — e é por
##      isso que ele quer a habilidade.
##
## O desbloqueio acontece na clareira a leste: um pedaço de margem sem
## ameaça, com uma lagoa pequena. Chegar lá exige passar pelo cardume, e a
## marca só aparece com o Faro.

signal marcada(no: Node2D)

const LADO := 32

## Cada nó criado em código, para o nível poder ser remontado na troca de fase.
var _nos: Array[Node] = []
## Já montou alguma vez? O Controlador usa para não montar duas vezes.
var montada: bool = false
## Onde Luma nasce nesta fase. O menu usa isto ao recomeçar, para ela não
## voltar no lugar exato onde o jogador parou.
var ponto_inicial: Vector2 = Vector2.ZERO

@export var tilemap_path: NodePath = ^"../TileMapLayer"


## A progressão mora num autoload que não existe em teste `-s`. Ver
## scripts/game/prog.gd para o porquê. Aqui só o atalho.
func _p() -> Node:
	return get_tree().root.get_node_or_null("Progressao")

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
	if ativa != 1:
		return
	montar()


func montar() -> void:
	montada = true
	# get_parent() = "Fases"; o Main e o avo
	var fases := get_parent()
	var raiz: Node = fases.get_parent() if fases else self
	var tm := get_node_or_null(tilemap_path) as TileMapLayer
	if tm == null:
		tm = raiz.get_node_or_null("TileMapLayer") as TileMapLayer

	var mundo := raiz.get_node_or_null("Mundo")
	if mundo and mundo.has_method("montar"):
		mundo.montar(1, tm)

	_limpar()
	_posicionar_jogador(raiz, Vector2(3 * LADO + 16, 8 * LADO + 16))

	# --- Clarinera segura a leste: a pequena lagoa do nado (19, 3)
	var lagoa := _criar_marca(Vector2(19 * LADO + 16, 3 * LADO + 16), "nado", "lagoa")
	lagoa.ativada.connect(_ao_desbloquear)

	# --- Ameaças do rio
	_criar_peixe(Vector2(11 * LADO, 6 * LADO),
			Vector2(9 * LADO, 6 * LADO), Vector2(14 * LADO, 6 * LADO))
	_criar_peixe(Vector2(24 * LADO, 12 * LADO),
			Vector2(21 * LADO, 11 * LADO), Vector2(27 * LADO, 13 * LADO))

	_criar_cardume(Vector2(17 * LADO, 12 * LADO))
	_criar_cardume(Vector2(8 * LADO, 13 * LADO))

	# --- Rastros que apontam para a clareira
	_criar_rastro(Vector2(14 * LADO, 10 * LADO), 0)
	_criar_rastro(Vector2(16 * LADO, 8 * LADO), 1)
	_criar_rastro(Vector2(18 * LADO, 5 * LADO), 2)

	print("Fase 1 montada")


func _limpar() -> void:
	for n in _nos:
		if is_instance_valid(n):
			n.queue_free()
	_nos.clear()


func _posicionar_jogador(raiz: Node, pos: Vector2) -> void:
	ponto_inicial = pos
	var pl := raiz.get_node_or_null("Player")
	if pl:
		pl.global_position = pos
		var vitais := pl.get_node_or_null("Vitals")
		if vitais:
			vitais.vida = vitais.vida_maxima
			vitais.folego = vitais.folego_maximo
			vitais.emitir_tudo()


func _criar_marca(pos: Vector2, habilidade: String, visual: String) -> Node2D:
	var n := Node2D.new()
	n.set_script(load("res://scripts/world/marca_desbloqueio.gd"))
	n.position = pos
	n.set("habilidade", habilidade)
	n.set("tipo_visual", visual)
	add_child(n)
	_nos.append(n)
	marcada.emit(n)
	return n


func _criar_peixe(pos: Vector2, a: Vector2, b: Vector2) -> Node2D:
	var n := CharacterBody2D.new()
	n.set_script(load("res://scripts/actors/peixe_eletrico.gd"))
	n.position = pos
	n.set("ponto_a", a)
	n.set("ponto_b", b)
	var col := CollisionShape2D.new()
	var forma := CircleShape2D.new()
	forma.radius = 9.0
	col.shape = forma
	n.add_child(col)
	add_child(n)
	_nos.append(n)
	return n


func _criar_cardume(pos: Vector2) -> Node2D:
	var n := CharacterBody2D.new()
	n.set_script(load("res://scripts/actors/cardume_piranhas.gd"))
	n.position = pos
	n.set("centro", pos)
	var col := CollisionShape2D.new()
	var forma := CircleShape2D.new()
	forma.radius = 12.0
	col.shape = forma
	n.add_child(col)
	add_child(n)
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


func _ao_desbloquear(habilidade: String) -> void:
	# Quem mostra a tela é o gerenciador: ele sabe pausar o jogo e voltar.
	# Sobe a árvore até achar, em vez de contar níveis: a hierarquia muda
	# quando a fase passa a viver em outro nó, e contar níveis quebrou uma vez.
	var atual: Node = self
	var ger: Node = null
	while atual != null:
		ger = atual.get_node_or_null("Gerenciador")
		if ger != null:
			break
		atual = atual.get_parent()
	if ger and ger.has_method("mostrar_aprendizado"):
		ger.mostrar_aprendizado(habilidade)
	else:
		var p := _p()
		if p:
			p.desbloquear(habilidade)
