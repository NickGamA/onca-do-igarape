extends Node2D
## Marca de desbloqueio — o lugar secreto de cada fase (E13)
##
## É onde Luma aprende: a pequena lagoa da fase 1 (nado) e a pedra com a
## cabeça da mãe na fase 2 (esquiva). O TDE1 pede que a progressão seja
## narrativa, não um número subindo — a habilidade vem de uma memória, então
## o desbloqueio tem de acontecer num LUGAR, com uma história.
##
## Duas regras que fazem isso funcionar como descoberta:
##
## 1. A MARCA SÓ APARECE COM O FARO. Sem parar 2 segundos, quem passa por
##    cima não vê nada. O Faro deixa de ser um enfeite da E04 e passa a ser
##    a chave do jogo: é ele que revela a passagem secreta.
##
## 2. A INTERAÇÃO É UM ATO, NÃO UM TOQUE. Precisa estar encostada e apertar
##    a ação. Se bastasse andar por cima, o jogador desbloquearia sem saber
##    o que aconteceu.
##
## Quando ativada, a marca avisa o gerenciador de telas, que mostra a cena do
## aprendizado e depois devolve o controle.

signal ativada(habilidade: String)

## Qual habilidade esta marca concede.
@export_enum("nado", "esquiva", "camuflagem") var habilidade: String = "nado"
## Tipo visual: lagoa (nado) ou pedra da mãe (esquiva).
@export_enum("lagoa", "pedra", "vegetacao") var tipo_visual: String = "lagoa"
## Se exige o faro ativo para sequer ser visível.
@export var exige_faro: bool = true
## Raio de interação.
@export var raio: float = 26.0

var revelada: bool = false
var usada: bool = false
var _intensidade: float = 0.0
var _alvo: float = 0.0
var _tempo: float = 0.0
var _pulso: float = 0.0
var _alvo_jogador: Node2D

const NOITE := Color("#101D24")
const MARFIM := Color("#F4E8C9")
const AGUA := Color("#0E5763")
const FOLHA := Color("#63B39A")
const AMBAR := Color("#E9B96E")
const CORAL := Color("#F87863")


func _ready() -> void:
	add_to_group("rastro")        # o Faro revela pelo grupo dos rastros
	add_to_group("marca")
	modulate.a = 0.0 if exige_faro else 1.0
	_intensidade = 0.0 if exige_faro else 1.0
	_alvo = 0.0 if exige_faro else 1.0
	_alvo_jogador = _achar_jogador()
	if not exige_faro:
		revelada = true


func _achar_jogador() -> Node2D:
	var atual: Node = self
	while atual != null:
		var p := atual.get_node_or_null("Player")
		if p is Node2D:
			return p
		atual = atual.get_parent()
	var lista := get_tree().get_nodes_in_group("player")
	return lista[0] as Node2D if not lista.is_empty() else null


## Chamado pelo RastroSensorial quando o Faro liga/desliga.
func definir_revelado(valor: bool) -> void:
	revelada = valor
	_alvo = 1.0 if valor else 0.0


func _process(delta: float) -> void:
	_tempo += delta
	_pulso = 0.5 + 0.5 * sin(_tempo * 2.4)

	if not is_equal_approx(_intensidade, _alvo):
		_intensidade = move_toward(_intensidade, _alvo, delta / 0.25)
		modulate.a = _intensidade

	# interação: estar perto E apertar. Só existe se estiver revelada.
	if usada or _alvo_jogador == null:
		return
	if not revelada and exige_faro:
		return
	if global_position.distance_to(_alvo_jogador.global_position) > raio:
		return
	if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ui_accept"):
		_ativar()

	queue_redraw()


func _ativar() -> void:
	if usada:
		return
	usada = true
	ativada.emit(habilidade)


# ------------------------------------------------------------------ desenho

func _draw() -> void:
	if _intensidade <= 0.01:
		return
	match tipo_visual:
		"lagoa":
			_desenhar_lagoa()
		"pedra":
			_desenhar_pedra()
		_:
			_desenhar_lagoa()

	# o anel de "pode interagir" aparece quando o jogador está no alcance
	if not usada and _alvo_jogador and \
			global_position.distance_to(_alvo_jogador.global_position) <= raio:
		draw_arc(Vector2.ZERO, raio, 0, TAU, 32,
				Color(AMBAR, 0.35 + 0.35 * _pulso), 2.0, true)
		# seta para cima: "aperte E"
		var y := -30.0 - 3.0 * _pulso
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, y), Vector2(-5, y - 7), Vector2(5, y - 7)
		]), Color(AMBAR, 0.9))


## Pequena lagoa com marcas na borda — a água que ensina a nadar.
func _desenhar_lagoa() -> void:
	var r: float = 22.0 + 1.2 * _pulso
	draw_circle(Vector2.ZERO, r, Color(AGUA, 0.75))
	draw_arc(Vector2.ZERO, r, 0, TAU, 32, Color(FOLHA, 0.55), 1.5, true)
	# ondulações concêntricas
	for i in 3:
		var rr: float = 8.0 + fmod(_tempo * 9.0 + i * 8.0, 18.0)
		draw_arc(Vector2.ZERO, rr, 0, TAU, 24,
				Color(FOLHA, (1.0 - rr / 26.0) * 0.4), 1.0, true)
	# três marcas de garra na borda (o "interagir" com uma das marcas)
	for i in 3:
		var a: float = -0.5 + float(i) * 0.5
		var p := Vector2(cos(a) * (r + 5.0), sin(a) * (r + 5.0) * 0.7)
		draw_line(p, p + Vector2(0, -6), Color(AMBAR, 0.85), 1.4, true)


## Pedra com o formato da cabeça da mãe, sob um feixe de luz.
func _desenhar_pedra() -> void:
	# feixe de luz que desce do topo
	for i in 5:
		var w: float = 10.0 + i * 3.0
		draw_line(Vector2(-w, -46), Vector2(-w * 0.35, -6),
				Color(AMBAR, 0.05 + 0.03 * i), 3.0, true)
		draw_line(Vector2(w, -46), Vector2(w * 0.35, -6),
				Color(AMBAR, 0.05 + 0.03 * i), 3.0, true)

	# a pedra: silhueta arredondada com duas orelhas
	draw_colored_polygon(PackedVector2Array([
		Vector2(-13, 8), Vector2(-15, -6), Vector2(-10, -12),
		Vector2(-7, -6), Vector2(7, -6), Vector2(10, -12),
		Vector2(15, -6), Vector2(13, 8)
	]), Color("#3E4A48"))
	# brilho do topo (a luz batendo)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-7, -6), Vector2(-10, -12), Vector2(-4, -8)
	]), Color(AMBAR, 0.5 + 0.3 * _pulso))
	# olhos sugeridos
	draw_circle(Vector2(-4, -1), 1.4, NOITE)
	draw_circle(Vector2(4, -1), 1.4, NOITE)
	# vegetação densa ao redor
	for i in 10:
		var a: float = TAU * float(i) / 10.0
		var p := Vector2(cos(a) * 20.0, sin(a) * 12.0 + 6.0)
		draw_colored_polygon(PackedVector2Array([
			p, p + Vector2(-2, -7), p + Vector2(2, -6)
		]), Color(FOLHA, 0.55))
