extends CharacterBody2D
## Sucuri Territorial — minichefe (E08)
##
## Implementa a seção 5.2 do TDE1 ao pé da letra. São três fases num ciclo:
##
##   OBSERVAÇÃO (2,0 s)  — enrolada, guarda alta. É quando o jogador se aproxima
##                          ou foge. Não é vulnerável, mas também não ameaça.
##   TELEGRAFIA  (1,5 s) — recolhe o tronco e tensiona. Ondulações de choque
##                          correm pelo chão. É o aviso, e o documento é
##                          explícito no tempo: 1,5 segundo.
##   BOTE                — dispara reto na direção que travou na telegrafia.
##                          Quem saiu do caminho sobrevive; quem ficou, toma dano.
##   RECUPERAÇÃO (2,0 s) — guarda baixa, região dorsal exposta. É a janela de
##                          punição: a mordida carregada entra com dano massivo.
##
## Por que a direção trava na telegrafia: se o bote perseguisse o jogador, não
## haveria esquiva possível — só corrida. Travando a linha no início do aviso,
## a esquiva lateral funciona, que é exatamente o "flanco lateral" descrito.
##
## Dano por fase do bote: acertar em cheio tira 1; encostar no corpo enrolado
## (guarda alta) tira 1 com recuo. A janela de punição não machuca quem entra —
## é o prêmio por ter esquivado.

signal vida_alterada(atual: int, maxima: int)
signal fase_alterada(fase_nome: String)
signal telegrafia_iniciada(direcao: Vector2)
signal bote_iniciado(direcao: Vector2)
signal janela_punicao_aberta
signal morreu

enum Fase { OBSERVACAO, TELEGRAFIA, BOTE, RECUPERACAO, MORTO }

const NOME_FASE := {
	Fase.OBSERVACAO: "observacao",
	Fase.TELEGRAFIA: "telegrafia",
	Fase.BOTE: "bote",
	Fase.RECUPERACAO: "recuperacao",
	Fase.MORTO: "morto",
}

## Tempos do documento (seção 5.2). Alterar aqui é alterar a regra do jogo.
const T_OBSERVACAO := 2.0
const T_TELEGRAFIA := 1.5
const T_RECUPERACAO := 2.0

## Velocidade do bote. Alto o bastante para assustar, baixo o bastante para
## uma esquiva de 0,34 s (E05) sair do caminho.
const VEL_BOTE := 340.0
const VEL_OBSERVACAO := 26.0

## Alcance do bote, em pixels. Depois disso ele para e entra em recuperação.
const ALCANCE_BOTE := 210.0

@export var vida_maxima: int = 8
@export var dano_bote: int = 1
## Distância em que começa a telegrafia. Fora disso, só observa.
@export var raio_ameaca: float = 150.0

var vida: int = 8
var fase: Fase = Fase.OBSERVACAO
var vivo: bool = true

var _tempo: float = 0.0
var _direcao_bote: Vector2 = Vector2.RIGHT
var _origem_bote: Vector2 = Vector2.ZERO
var _jogador: Node2D
var _piscar: float = 0.0
var _ondulacao: float = 0.0
## Verdadeiro entre o início da recuperação e o fim dela — o teste e o HUD usam.
var janela_aberta: bool = false


func _ready() -> void:
	add_to_group("inimigo")
	add_to_group("chefe")
	vida = vida_maxima
	_jogador = _achar_jogador()
	fase_alterada.emit(NOME_FASE[fase])


## get_current_scene() devolve nulo quando a cena é instanciada por um script
## de teste (-s), então o chefe nunca achava o jogador e o ciclo não começava.
## Aqui procura subindo pela árvore e, se não achar, pelo grupo "player".
func _achar_jogador() -> Node2D:
	var atual: Node = self
	while atual != null:
		var p := atual.get_node_or_null("Player")
		if p is Node2D:
			return p
		atual = atual.get_parent()
	var lista := get_tree().get_nodes_in_group("player")
	if not lista.is_empty():
		return lista[0] as Node2D
	return null


func _physics_process(delta: float) -> void:
	if fase == Fase.MORTO:
		return

	if _piscar > 0.0:
		_piscar = maxf(_piscar - delta, 0.0)

	_tempo += delta
	_ondulacao += delta

	match fase:
		Fase.OBSERVACAO:
			_fase_observacao(delta)
		Fase.TELEGRAFIA:
			_fase_telegrafia()
		Fase.BOTE:
			_fase_bote(delta)
		Fase.RECUPERACAO:
			_fase_recuperacao()

	move_and_slide()
	queue_redraw()


# ----------------------------------------------------------------- fases

func _fase_observacao(delta: float) -> void:
	fase = Fase.OBSERVACAO

	# Passeia devagar perto do jogador, mantendo distância. Sem isso ela fica
	# parada feito estátua e a luta perde vida.
	if _jogador:
		var para := _jogador.global_position - global_position
		var dist := para.length()
		if dist > raio_ameaca * 0.9:
			velocity = para.normalized() * VEL_OBSERVACAO
		else:
			velocity = velocity.move_toward(Vector2.ZERO, 200.0 * delta)

	if _tempo >= T_OBSERVACAO and _jogador:
		var dist := _jogador.global_position.distance_to(global_position)
		if dist <= raio_ameaca:
			_entrar_telegrafia()


func _entrar_telegrafia() -> void:
	fase = Fase.TELEGRAFIA
	_tempo = 0.0
	velocity = Vector2.ZERO
	# A DIREÇÃO TRAVA AQUI, no começo do aviso. É o que dá ao jogador uma
	# esquiva possível: ele vê para onde o bote vai e sai do caminho.
	if _jogador == null:
		_jogador = _achar_jogador()
	if _jogador == null:
		fase = Fase.OBSERVACAO
		_tempo = 0.0
		return
	_direcao_bote = (_jogador.global_position - global_position).normalized()
	fase_alterada.emit(NOME_FASE[fase])
	telegrafia_iniciada.emit(_direcao_bote)


func _fase_telegrafia() -> void:
	velocity = Vector2.ZERO
	if _tempo >= T_TELEGRAFIA:
		fase = Fase.BOTE
		_tempo = 0.0
		_origem_bote = global_position
		fase_alterada.emit(NOME_FASE[fase])
		bote_iniciado.emit(_direcao_bote)


func _fase_bote(delta: float) -> void:
	velocity = _direcao_bote * VEL_BOTE
	var percorrido := global_position.distance_to(_origem_bote)

	# Dano ao encostar durante o bote
	if _jogador and global_position.distance_to(_jogador.global_position) < 22.0:
		var vitais := _jogador.get_node_or_null("Vitals")
		if vitais and vitais.has_method("receber_dano"):
			vitais.receber_dano(dano_bote)
			# empurra o jogador para o lado, para não grudar
			var empurrao := (global_position - _jogador.global_position).normalized()
			_jogador.global_position += empurrao * 6.0

	if percorrido >= ALCANCE_BOTE or _tempo >= 1.2:
		fase = Fase.RECUPERACAO
		_tempo = 0.0
		velocity = Vector2.ZERO
		janela_aberta = true
		fase_alterada.emit(NOME_FASE[fase])
		janela_punicao_aberta.emit()


func _fase_recuperacao() -> void:
	velocity = velocity.move_toward(Vector2.ZERO, 900.0)
	if _tempo >= T_RECUPERACAO:
		janela_aberta = false
		fase = Fase.OBSERVACAO
		_tempo = 0.0
		fase_alterada.emit(NOME_FASE[fase])


# ----------------------------------------------------------------- dano

## Chamado pelo Combate de Luma. O dano é multiplicado durante a janela de
## punição — é o "dano massivo" da seção 5.2, e é a razão de a janela existir.
func receber_dano(quantidade: int, direcao: Vector2 = Vector2.ZERO) -> void:
	if fase == Fase.MORTO:
		return

	var multiplicador := 2 if janela_aberta else 1
	vida = maxi(vida - quantidade * multiplicador, 0)
	_piscar = 0.18
	vida_alterada.emit(vida, vida_maxima)

	if vida <= 0:
		_morrer()
		return

	# Dano fora da janela interrompe o ciclo e devolve à observação: sem isso
	# o jogador poderia bater sem consequência e a luta viraria esponja.
	if not janela_aberta:
		fase = Fase.OBSERVACAO
		_tempo = 0.0
		fase_alterada.emit(NOME_FASE[fase])
	queue_redraw()


func _morrer() -> void:
	fase = Fase.MORTO
	vivo = false
	janela_aberta = false
	velocity = Vector2.ZERO
	fase_alterada.emit(NOME_FASE[fase])
	morreu.emit()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 1.2)
	tween.tween_callback(queue_free)


## Porcentagem de vida, para a barra do HUD.
func fracao_vida() -> float:
	return float(vida) / float(maxi(vida_maxima, 1))


# ----------------------------------------------------------------- desenho

func _draw() -> void:
	var enrolada := fase in [Fase.OBSERVACAO, Fase.TELEGRAFIA, Fase.RECUPERACAO]
	var tensao := 0.0
	if fase == Fase.TELEGRAFIA:
		tensao = clampf(_tempo / T_TELEGRAFIA, 0.0, 1.0)

	# --- ondulações de choque no solo (a "telegrafia visual" do documento)
	if fase == Fase.TELEGRAFIA:
		for i in 3:
			var t := fmod(_ondulacao * 1.6 + float(i) / 3.0, 1.0)
			var r := 18.0 + t * 74.0
			var alfa := (1.0 - t) * 0.55
			draw_arc(Vector2(0, 4), r, 0, TAU, 30,
					Color(0xF8, 0x78, 0x63, alfa), 2.0, true)

	# --- corpo
	if enrolada:
		_desenhar_enrolada(tensao)
	else:
		_desenhar_estendida()


func _desenhar_enrolada(tensao: float) -> void:
	var noite := Color("#101D24")
	var corpo := Color("#2A4A38") if fase == Fase.OBSERVACAO else Color("#3E5F45")

	# Espiral: anéis concêntricos com folga crescente. Na telegrafia as voltas
	# apertam — o corpo "recolhe", como a seção 5.2 descreve.
	var voltas := 3
	for i in voltas:
		var raio := (20.0 - i * 4.5) * (1.0 - tensao * 0.18)
		var desloc := Vector2(tensao * 1.5, 0)
		draw_arc(desloc, raio, 0.35, TAU - 0.15, 22, corpo, 4.0, true)

	# manchas dorsais claras, o padrão da sucuri
	for i in 6:
		var ang := float(i) * 1.05 + 0.4
		var r := 17.0 + sin(float(i) * 2.3) * 3.0
		var p := Vector2(cos(ang), sin(ang)) * r
		draw_circle(p, 2.1, Color(0x8C, 0xA8, 0x7A, 0.85))

	# cabeça: entra na frente quando tensiona
	var frente := Vector2(0, -6)
	if fase == Fase.TELEGRAFIA:
		frente = Vector2(tensao * 3.0, -6 - tensao * 4.0)
	draw_circle(frente, 7.5, corpo.darkened(0.15))
	draw_arc(frente, 7.5, 0, TAU, 16, noite, 1.5, true)

	# olhos: coral quando telegrafa, âmbar no resto
	var cor_olho := Color("#F87863") if fase == Fase.TELEGRAFIA else Color("#E9B96E")
	draw_circle(frente + Vector2(-3.0, -2.0), 1.4, cor_olho)
	draw_circle(frente + Vector2(3.0, -2.0), 1.4, cor_olho)

	# língua bífida, só na telegrafia
	if fase == Fase.TELEGRAFIA:
		var topo := frente + Vector2(0, -9 - tensao * 5.0)
		draw_line(frente + Vector2(0, -7), topo, Color("#C24E3C"), 1.2, true)
		draw_line(topo, topo + Vector2(-2.5, -3), Color("#C24E3C"), 1.0, true)
		draw_line(topo, topo + Vector2(2.5, -3), Color("#C24E3C"), 1.0, true)


func _desenhar_estendida() -> void:
	var noite := Color("#101D24")
	var corpo := Color("#3E5F45")
	var cabeca := global_position + _direcao_bote * 26.0
	var cauda := -_direcao_bote * 22.0

	draw_line(cauda, _direcao_bote * 22.0, corpo, 9.0, true)
	draw_line(cauda * 1.4, _direcao_bote * 8.0, corpo.darkened(0.25), 6.0, true)

	# manchas ao longo do corpo esticado
	for i in 5:
		var t := -0.7 + float(i) * 0.35
		draw_circle(_direcao_bote * (t * 26.0), 2.0, Color(0x8C, 0xA8, 0x7A, 0.8))

	var local_cabeca := to_local(cabeca)
	draw_circle(local_cabeca, 7.0, corpo.darkened(0.1))
	draw_arc(local_cabeca, 7.0, 0, TAU, 16, noite, 1.5, true)
	draw_circle(local_cabeca + _direcao_bote.rotated(-1.1) * 4.0, 1.4, Color("#F87863"))
	draw_circle(local_cabeca + _direcao_bote.rotated(1.1) * 4.0, 1.4, Color("#F87863"))

	# rastro de deslocamento do bote
	for i in 3:
		var t := 0.35 + float(i) * 0.25
		draw_circle(-_direcao_bote * (18.0 * t + 6.0), 5.0 - i,
				Color(0xF8, 0x78, 0x63, 0.16))
