extends Node2D
## Combate de Luma (E05)
##
## Três ações, cada uma com um custo e um propósito diferente. A regra que
## organiza tudo: **fôlego é o recurso que decide**, não a vida.
##
##   ataque rápido  — barato (8), dano 1, termina rápido. É o "bater e sair".
##   ataque carregado — caro (22), dano 2 (+2 se carregou até o fim). É o
##                     compromisso: se errar, você está sem fôlego e exposto.
##   esquiva        — 18, 0,24 s de invulnerabilidade. É a resposta, não o ataque.
##
## Isso é o que o TDE1 descreve na seção 5: o jogador escolhe entre arriscar
## e recuar, e a escolha tem preço. Se tudo custasse o mesmo, não haveria escolha.
##
## A detecção do golpe usa consulta direta ao espaço físico, não Area2D. Motivo:
## uma Area2D precisa esperar o próximo frame para ver o que está dentro dela,
## e no meio de uma janela de dano de 0,1 s isso já é tarde. A consulta direta
## é síncrona, determinística e testável.

signal ataque_iniciado(tipo: String)
signal golpe_conectou(alvo: Node, dano: int)
signal sem_folego
signal esquiva_bloqueada

enum Acao { LIVRE, PREPARO, ATIVO, RECUPERACAO, ESQUIVANDO }

## Tempos em segundos. Curados à mão para dar peso: preparo curto = resposta,
## preparo longo = compromisso.
const RAPIDO := {
	"preparo": 0.09, "ativo": 0.10, "recuperacao": 0.16,
	"custo": 8.0, "dano": 1, "alcance": 24.0, "raio": 18.0, "avanco": 34.0,
}

const CARREGADO := {
	"preparo": 0.26, "ativo": 0.16, "recuperacao": 0.30,
	"custo": 22.0, "dano": 2, "alcance": 32.0, "raio": 24.0, "avanco": 68.0,
}

const ESQUIVA := {
	"duracao": 0.34, "invencivel": 0.24, "custo": 18.0, "distancia": 92.0,
}

## Tempo de carga para o ataque carregado ficar no máximo.
const CARGA_MAXIMA := 0.85
const DANO_CARGA_MAXIMA := 2

const COR_RAPIDO := Color("#F4E8C9")
const COR_CARREGADO := Color("#E9B96E")
const COR_ESQUIVA := Color("#63B39A")

@export var raio_do_alvo: float = 0.0

var acao: Acao = Acao.LIVRE
## Verdadeiro enquanto qualquer ação impede o movimento normal.
var ocupado: bool = false
## Quanto já carregou, de 0 a 1. O HUD e o desenho usam para mostrar a carga.
var carga: float = 0.0

var _tempo: float = 0.0
var _dados: Dictionary = {}
var _dano_do_golpe: int = 0
var _carregando: bool = false
var _acertou: bool = false
var _traco: float = 0.0        # 1 → 0, anima o rastro do golpe
var _traco_cor: Color = COR_RAPIDO
var _traco_dir: Vector2 = Vector2.RIGHT
var _traco_alcance: float = 24.0

@onready var _player: CharacterBody2D = get_parent()


## A progressão mora num autoload que não existe em teste `-s`. Ver
## scripts/game/prog.gd para o porquê. Aqui só o atalho.
func _p() -> Node:
	return get_tree().root.get_node_or_null("Progressao")

func _ready() -> void:
	# O Combate precisa rodar ANTES do _physics_process do Player: ele é quem
	# escreve velocity e chama move_and_slide durante a ação. Sem essa
	# prioridade, o Player moveria com a velocidade do frame anterior.
	process_physics_priority = -10
@onready var _vitais: Node = get_parent().get_node_or_null("Vitals")


func _physics_process(delta: float) -> void:
	if _traco > 0.0:
		_traco = maxf(_traco - delta * 4.0, 0.0)
		queue_redraw()

	if acao == Acao.LIVRE:
		_ler_entrada(delta)
		return

	# Quem dirige o movimento durante a ação é este nó, não o Player.
	# O Player só pergunta "estou ocupado?" e sai do caminho.
	var deslocamento := avancar_tempo(delta)
	if _player:
		_player.velocity = deslocamento / maxf(delta, 0.0001)
		_player.move_and_slide()
		# a esquiva e o avanço do golpe também não podem sair do mapa
		if _player.has_method("conter_no_mapa"):
			_player.conter_no_mapa()


func _ler_entrada(delta: float) -> void:
	if _player == null:
		return
	# A trava do Player vale para o combate: sem ela, apertar Enter no menu
	# não acionaria a esquiva, mas apertar Espaço ainda acionaria.
	if "trava_input" in _player and _player.trava_input > 0.0:
		return

	# Esquiva tem prioridade: quando o jogador aperta, é porque quer sair.
	if Input.is_action_just_pressed("dodge_roll"):
		# REGRA DE PROGRESSÃO: a esquiva é conquistada na fase 2. Antes disso
		# o botão responde com um aviso, não com o movimento — um botão que
		# não faz nada pareceria bug; um aviso ensina que existe algo a ganhar.
		if not _p().tem("esquiva"):
			esquiva_bloqueada.emit()
			return
		_iniciar_esquiva()
		return

	if Input.is_action_just_pressed("quick_attack"):
		_iniciar_ataque(RAPIDO, COR_RAPIDO, 1, "rapido")
		return

	if Input.is_action_just_pressed("charged_attack"):
		# Só começa a carregar se houver fôlego para o custo MÍNIMO.
		if not _pode_pagar(float(CARREGADO["custo"]) * 0.55):
			sem_folego.emit()
			return
		_carregando = true
		carga = 0.0
		return

	if _carregando:
		if Input.is_action_pressed("charged_attack"):
			carga = minf(carga + delta / CARGA_MAXIMA, 1.0)
		else:
			# Soltou: dispara com o dano que a carga conquistou.
			var extra := 0
			if carga >= 1.0:
				extra = DANO_CARGA_MAXIMA
			elif carga >= 0.5:
				extra = 1
			var carga_final := carga
			_carregando = false
			carga = 0.0
			_iniciar_ataque(CARREGADO, COR_CARREGADO,
					CARREGADO["dano"] + extra, "carregado", 0.55 + 0.45 * carga_final)
		queue_redraw()


func _pode_pagar(custo: float) -> bool:
	if _vitais == null:
		return true
	return _vitais.tem_folego(custo)


func _pagar(custo: float) -> bool:
	if _vitais == null:
		return true
	return _vitais.gastar_folego(custo)


## A carga é consumida no INSTANTE do disparo, não no aperto. Assim, segurar
## sem soltar não gasta fôlego — e soltar no ar não cobra duas vezes.
func _custo_carregado() -> float:
	return float(CARREGADO["custo"]) * (0.55 + 0.45 * carga)


func _iniciar_ataque(dados: Dictionary, cor: Color, dano: int, nome: String,
		fator_custo: float = 1.0) -> void:
	# Atacar revela quem está camuflada. Sem isso, a camuflagem vira o jogo
	# inteiro: o jogador bateria de dentro do esconderijo sem nunca sair.
	var camu: Node = get_parent().get_node_or_null("Camuflagem")
	if camu and camu.has_method("revelar"):
		camu.revelar()

	var custo: float = float(dados["custo"]) * fator_custo
	if not _pagar(custo):
		sem_folego.emit()
		return

	acao = Acao.PREPARO
	ocupado = true
	_dados = dados
	_dano_do_golpe = dano
	_tempo = 0.0
	_acertou = false
	_traco_cor = cor
	_traco_dir = _direcao()
	_traco_alcance = dados["alcance"]
	_traco = 1.0
	ataque_iniciado.emit(nome)
	queue_redraw()


func _iniciar_esquiva() -> void:
	# A esquiva também revela, pelo mesmo motivo do ataque.
	var camu: Node = get_parent().get_node_or_null("Camuflagem")
	if camu and camu.has_method("revelar"):
		camu.revelar()

	if not _pagar(ESQUIVA["custo"]):
		sem_folego.emit()
		return

	acao = Acao.ESQUIVANDO
	ocupado = true
	_tempo = 0.0
	_dados = ESQUIVA
	_traco_cor = COR_ESQUIVA
	_traco_dir = _direcao()
	_traco_alcance = 18.0
	_traco = 1.0

	if _vitais:
		_vitais.ficar_invencivel(ESQUIVA["invencivel"])
	ataque_iniciado.emit("esquiva")


## Chamado pelo Player a cada frame enquanto uma ação está em curso.
## Retorna o deslocamento extra que a ação impõe (o "avanço" do golpe).
func avancar_tempo(delta: float) -> Vector2:
	_tempo += delta
	var deslocamento := Vector2.ZERO

	match acao:
		Acao.PREPARO:
			if _tempo >= _dados["preparo"]:
				acao = Acao.ATIVO
				_tempo = 0.0
				_desferir()

		Acao.ATIVO:
			# Avanço só na primeira metade da janela ativa: o corpo "entra" no
			# golpe e depois trava. O total percorrido é o valor de 'avanco'.
			var janela: float = float(_dados.get("ativo", 0.0)) * 0.5
			if janela > 0.0 and _tempo <= janela:
				deslocamento = _traco_dir * float(_dados.get("avanco", 0.0)) / janela * delta
			if _tempo >= _dados["ativo"]:
				acao = Acao.RECUPERACAO
				_tempo = 0.0

		Acao.RECUPERACAO:
			if _tempo >= _dados["recuperacao"]:
				_encerrar()

		Acao.ESQUIVANDO:
			# Curva de saída: rápido no começo, freia no fim. É o que faz a
			# esquiva parecer um rolamento em vez de um teleporte.
			var fracao := _tempo / ESQUIVA["duracao"]
			if fracao < 1.0:
				# ∫(0→1)(1-t²)dt = 2/3, então dividir por 2/3 faz a distância
				# total percorrida bater exatamente com ESQUIVA["distancia"].
				var curva := 1.0 - pow(fracao, 2.0)
				deslocamento = _traco_dir * ESQUIVA["distancia"] * 1.5 * curva / ESQUIVA["duracao"] * delta
			if _tempo >= ESQUIVA["duracao"]:
				_encerrar()

	return deslocamento


func _desferir() -> void:
	if _acertou:
		return
	_acertou = true

	var dir := _traco_dir
	var centro := global_position + dir * float(_dados["alcance"])

	var forma := CircleShape2D.new()
	forma.radius = float(_dados["raio"])

	var consulta := PhysicsShapeQueryParameters2D.new()
	consulta.shape = forma
	consulta.transform = Transform2D(0.0, centro)
	consulta.collision_mask = 1 << 3   # camada "inimigo"
	consulta.collide_with_bodies = true
	consulta.collide_with_areas = false

	var espaco := get_world_2d().direct_space_state
	for resultado in espaco.intersect_shape(consulta, 8):
		var corpo = resultado.get("collider")
		if corpo and corpo.has_method("receber_dano"):
			corpo.receber_dano(_dano_do_golpe, dir)
			golpe_conectou.emit(corpo, _dano_do_golpe)


func _encerrar() -> void:
	acao = Acao.LIVRE
	ocupado = false
	_dados = {}
	_tempo = 0.0
	if _vitais and _vitais.has_method("liberar_recuperacao"):
		_vitais.liberar_recuperacao()


func _direcao() -> Vector2:
	if _player and "direcao_olhar" in _player:
		return _player.direcao_olhar
	return Vector2.DOWN


func _draw() -> void:
	# Anel de carga enquanto segura o ataque carregado.
	if _carregando:
		var cor := COR_CARREGADO
		draw_arc(Vector2(0, -10), 22.0, -PI * 0.5, -PI * 0.5 + TAU * carga,
				24, Color(cor, 0.85), 2.5, true)
		if carga >= 1.0:
			draw_arc(Vector2(0, -10), 26.0, 0, TAU, 24, Color(cor, 0.45), 1.5, true)

	# Rastro do golpe: meia-lua que se apaga.
	if _traco > 0.0:
		var centro := Vector2(0, -8) + _traco_dir * (_traco_alcance * 0.6)
		var base := _traco_dir.angle()
		var abertura := 1.9
		var raio := _traco_alcance * (0.7 + (1.0 - _traco) * 0.6)
		var pts := PackedVector2Array()
		var seg := 14
		for i in seg + 1:
			var a := base - abertura * 0.5 + abertura * float(i) / float(seg)
			pts.append(centro + Vector2(cos(a), sin(a)) * raio)
		for i in range(seg, 0, -1):
			var a := base - abertura * 0.5 + abertura * float(i) / float(seg)
			pts.append(centro + Vector2(cos(a), sin(a)) * raio * 0.62)
		draw_colored_polygon(pts, Color(_traco_cor, 0.42 * _traco))
		draw_arc(centro, raio, base - abertura * 0.5, base + abertura * 0.5,
				16, Color(_traco_cor, 0.85 * _traco), 2.0, true)
