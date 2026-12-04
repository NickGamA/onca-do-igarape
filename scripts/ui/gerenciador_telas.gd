extends Node
## Gerenciador de telas (E09)
##
## Implementa a matriz de transições da seção 4.7 do TDE1, literalmente:
##
##   Abertura     -> Espaço 3x ou Esc     -> Menu
##   Menu         -> "Jogar"              -> Gameplay
##   Menu         -> "Habilidades"        -> Painel
##   Gameplay     -> Tab                  -> Painel (pausa o motor)
##   Painel       -> Tab / Esc / Fechar   -> Gameplay (descongela)
##   Gameplay     -> vida de Luma = 0     -> Derrota
##   Derrota      -> "Tentar Novamente"   -> Gameplay (último checkpoint)
##   Gameplay     -> Colosso derrotado    -> Vitória
##   Vitória      -> "Menu"               -> Menu
##
## Por que um nó e não troca de cena: a matriz tem transições que voltam ao
## MESMO estado (pausa do painel, "tentar novamente"). Trocar de cena recriaria
## o nível inteiro e perderia o estado — exatamente o que "restaura a partir do
## último checkpoint" quer evitar. Aqui o jogo vive sob um contêiner que é
## pausado, mostrado ou escondido.

signal tela_trocada(nome: String)

const TELA_ABERTURA := "abertura"
const TELA_MENU := "menu"
const TELA_GAMEPLAY := "gameplay"
const TELA_PAINEL := "painel"
const TELA_DERROTA := "derrota"
const TELA_VITORIA := "vitoria"
## Aprendizado: a cena em que Luma descobre uma habilidade (E13).
const TELA_APRENDIZADO := "aprendizado"
## Escolha de fase: o jogador entra direto na fase que quiser (E13c).
const TELA_FASES := "fases"
## Abertura de fase: imagem + legenda antes de jogar (E15).
const TELA_ABERTURA_FASE := "abertura_fase"

## Quantas vezes o jogador precisa apertar espaço na abertura (seção 4.1).
const QUADROS_ABERTURA := 3

var tela_atual: String = TELA_ABERTURA
var quadro_abertura: int = 0
## Último ponto seguro. A derrota devolve Luma para aqui (seção 4.7).
var checkpoint: Vector2 = Vector2(320, 260)
var abertura_ja_vista: bool = false

## Habilidade sendo mostrada na tela de aprendizado.
var habilidade_aprendida: String = ""
## De onde voltar depois da cena de aprendizado.
var _voltar_para: String = TELA_GAMEPLAY
## Fase destacada na tela de escolha (0 = fase 1).
var fase_escolhida: int = 0
var _cima_antes: bool = false
var _esc_antes: bool = false
var _tab_antes: bool = false
## Opção destacada na tela de pausa (o antigo painel de habilidades).
##  0 CONTINUAR · 1 HABILIDADES · 2 ESCOLHER FASE · 3 MENU PRINCIPAL
var opcao_pausa: int = 0

## Itens da tela de pausa, na ordem em que aparecem.
const MENU_PAUSA := ["continuar", "habilidades", "fases", "menu"]
var _baixo_antes: bool = false

## Quantas fases tem o jogo, para a tela e para a navegação.
const TOTAL_FASES := 3

var _jogo: Node2D
var _camada_ui: CanvasLayer
var _tempo_tela: float = 0.0
## Segundos de bloqueio de input de tela logo após uma transição.
var _trava_transicao: float = 0.0
const TRAVA_TRANSICAO := 0.25

@onready var _raiz: Node = get_parent()


## A progressão mora num autoload que não existe em teste `-s`. Ver
## scripts/game/prog.gd para o porquê. Aqui só o atalho.
func _p() -> Node:
	return get_tree().root.get_node_or_null("Progressao")

func _ready() -> void:
	# PROCESS_MODE_ALWAYS é obrigatório: nas telas de painel/derrota/vitória
	# o motor é pausado, e um nó pausável deixaria de ler o input — o jogador
	# ficaria preso na tela sem poder sair.
	process_mode = Node.PROCESS_MODE_ALWAYS

	_jogo = _raiz.get_node_or_null("Jogo")
	_camada_ui = _raiz.get_node_or_null("UI")

	# vida zero em qualquer momento é derrota (linha da matriz)
	var pl := _achar("Player")
	if pl:
		var vitais := pl.get_node_or_null("Vitals")
		if vitais and vitais.has_signal("morreu"):
			vitais.morreu.connect(_ao_morrer)

	# créditos: o letreiro avisa quando o jogador confirma no fim
	var cred_ctl := _raiz.get_node_or_null("Creditos/Tela")
	if cred_ctl and cred_ctl.has_signal("pediu_menu"):
		if not cred_ctl.pediu_menu.is_connected(_ao_pedir_menu_nos_creditos):
			cred_ctl.pediu_menu.connect(_ao_pedir_menu_nos_creditos)

	# a abertura de fase é um Control dentro de um CanvasLayer próprio
	var intro_ctl := _raiz.get_node_or_null("IntroFase/Tela")
	if intro_ctl and intro_ctl.has_signal("terminou"):
		if not intro_ctl.terminou.is_connected(concluir_abertura_fase):
			intro_ctl.terminou.connect(concluir_abertura_fase)

	ir_para(TELA_ABERTURA)


## Confirmação sem Espaço (que é a esquiva). Enter, E ou clique esquerdo.
func _confirmou() -> bool:
	if Input.is_action_just_pressed("interact"):
		return true
	if Input.is_key_pressed(KEY_ENTER) and not _enter_antes:
		_enter_antes = true
		return true
	if not Input.is_key_pressed(KEY_ENTER):
		_enter_antes = false
	return false


var _enter_antes: bool = false


var _mouse_antes: bool = false


## Clique só na TRANSIÇÃO de solto para apertado. is_mouse_button_pressed()
## fica verdadeiro enquanto o botão está pressionado e confirmaria várias
## vezes na mesma tela.
func _clique() -> bool:
	var agora := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var disparou := agora and not _mouse_antes
	_mouse_antes = agora
	return disparou


func _aplicar_hover(indice: int) -> void:
	match tela_atual:
		TELA_MENU:
			_camada_ui.opcao_menu = indice
		TELA_DERROTA:
			_camada_ui.opcao_derrota = indice
		TELA_VITORIA:
			_camada_ui.opcao_vitoria = indice
		TELA_FASES:
			fase_escolhida = clampi(indice, 0, TOTAL_FASES - 1)
		TELA_PAINEL:
			if not mostrar_habilidades:
				opcao_pausa = clampi(indice, 0, MENU_PAUSA.size() - 1)


## Confirma a opção indicada, conforme a tela atual.
func _confirmar(indice: int) -> void:
	match tela_atual:
		TELA_MENU:
			# Três opções: 0 JOGAR, 1 HABILIDADES, 2 ESCOLHER FASE.
			acao_menu("jogar" if indice == 0
					else ("habilidades" if indice == 1 else "fases"))
		TELA_DERROTA:
			acao_derrota("tentar" if indice == 0 else "menu")
		TELA_VITORIA:
			acao_vitoria("menu")
		TELA_FASES:
			_entrar_na_fase(clampi(indice, 1, TOTAL_FASES))
		TELA_PAINEL:
			if mostrar_habilidades:
				mostrar_habilidades = false   # clique fecha as habilidades
			else:
				acao_pausa(MENU_PAUSA[clampi(indice, 0, MENU_PAUSA.size() - 1)])


## Navegação por teclado: W/S e setas verticais andam pela lista.
func _navegar_vertical(_propriedade: String, _total: int) -> void:
	if Input.is_action_just_pressed("move_up"):
		mover_selecao(-1)
	elif Input.is_action_just_pressed("move_down"):
		mover_selecao(1)


## Move a seleção uma casa para baixo (ou para cima), de forma circular.
func mover_selecao(direcao: int) -> void:
	if _camada_ui == null:
		return
	var prop := ""
	var total := 2
	match tela_atual:
		TELA_MENU:
			prop = "opcao_menu"
			total = 3          # JOGAR, HABILIDADES, ESCOLHER FASE
		TELA_DERROTA:
			prop = "opcao_derrota"
		TELA_VITORIA:
			return  # só tem um botão
		_:
			return
	var atual: int = _camada_ui.get(prop)
	_camada_ui.set(prop, (atual + direcao + total) % total)


## Sobe e desce a lista de fases.
## Confirma a fase destacada. Enter, E ou clique.
func _confirmar_fase_escolhida() -> void:
	_entrar_na_fase(fase_escolhida + 1)


func _navegar_fases() -> void:
	# Detecção por BORDA, não por is_action_just_pressed().
	#
	# Motivo concreto: `just_pressed` vale para o frame de PROCESSO e é
	# consumido uma vez; quando o teste roda em headless, o input de um frame
	# já não é "recém-apertado" no seguinte e a navegação ficava surda. Guardar
	# o estado do frame anterior e reagir à transição funciona nos dois modos e
	# ainda impede repetição ao segurar a tecla.
	var agora_cima: bool = Input.is_action_pressed("move_up")
	var agora_baixo: bool = Input.is_action_pressed("move_down")
	if agora_cima and not _cima_antes:
		fase_escolhida = (fase_escolhida - 1 + TOTAL_FASES) % TOTAL_FASES
	elif agora_baixo and not _baixo_antes:
		fase_escolhida = (fase_escolhida + 1) % TOTAL_FASES
	_cima_antes = agora_cima
	_baixo_antes = agora_baixo


## Entra na fase escolhida.
##
## Por que liberar as habilidades ao escolher uma fase direto: a escolha é uma
## ferramenta de revisão e de teste — quem pula para a fase 2 quer ver a fase 2,
## não repetir a busca da pedra. Cada fase desbloqueia o que ela mesma exige,
## e o jogador que veio jogando normalmente já as tem.
func _entrar_na_fase(numero: int) -> void:
	checkpoint = Vector2.ZERO
	abrir_abertura_fase(numero)


## Volta à escolha de fase (chamada do painel e da vitória).
func abrir_fases() -> void:
	fase_escolhida = 0
	ir_para(TELA_FASES)


## Sobe e desce as opções da pausa. Borda, não just_pressed (ver menu).
func _navegar_pausa() -> void:
	var cima: bool = Input.is_action_pressed("move_up")
	var baixo: bool = Input.is_action_pressed("move_down")
	if cima and not _cima_antes:
		opcao_pausa = (opcao_pausa - 1 + MENU_PAUSA.size()) % MENU_PAUSA.size()
	elif baixo and not _baixo_antes:
		opcao_pausa = (opcao_pausa + 1) % MENU_PAUSA.size()
	_cima_antes = cima
	_baixo_antes = baixo


## Executa a opção escolhida na pausa.
func acao_pausa(qual: String) -> void:
	match qual:
		"continuar":
			ir_para(TELA_GAMEPLAY)
		"habilidades":
			mostrar_habilidades = true
		"fases":
			abrir_fases()
		"menu":
			voltar_ao_menu()


## Volta ao menu principal descartando o que estava em jogo.
##
## Por que recomeçar a fase: o menu é ponto de partida, não pausa. Se o
## jogador sair no meio de uma luta com metade da vida e voltar por "JOGAR",
## ele espera começar de novo — não ressuscitar sangrando no lugar onde parou.
## A progressão (habilidades e fase) é preservada; o posicionamento não.
func voltar_ao_menu() -> void:
	var pl := _achar("Player")
	if pl:
		var vitais := pl.get_node_or_null("Vitals")
		if vitais:
			vitais.vida = vitais.vida_maxima
			vitais.folego = vitais.folego_maximo
			vitais.emitir_tudo()
		if "presa" in pl:
			pl.presa = false
		if "trava_input" in pl:
			pl.trava_input = 0.3
		# Devolve ao início da fase: sair da pausa deixando Luma no meio do
		# rio fazia ela continuar nadando (e gastando fôlego) atrás do menu.
		var inicio := _ponto_inicial_da_fase()
		if inicio != Vector2.ZERO:
			pl.global_position = inicio
	checkpoint = Vector2.ZERO
	opcao_pausa = 0
	mostrar_habilidades = false
	ir_para(TELA_MENU)


## Verdadeiro quando a tela de pausa está mostrando o painel de habilidades
## em vez do menu de opções.
var mostrar_habilidades: bool = false
## Fase cuja abertura está na tela, para o Enter saber onde entrar.
var _abertura_fase_pendente: int = 1


func _navegar_menu() -> void:
	# Borda, não just_pressed: em headless o just_pressed se perde entre
	# frames e o menu ficava surdo. O mesmo vale para a tela de fases.
	var cima: bool = Input.is_action_pressed("move_up")
	var baixo: bool = Input.is_action_pressed("move_down")
	if cima and not _cima_antes:
		mover_selecao(-1)
	elif baixo and not _baixo_antes:
		mover_selecao(1)
	_cima_antes = cima
	_baixo_antes = baixo


## Zera o movimento do Player enquanto uma tela está aberta.
##
## As telas de menu e de escolha de fase são desenhadas sobre o mundo, e o
## Player continua processando por baixo. Sem isto, cada seta apertada para
## navegar a lista movia Luma para o lado.
func _parar_jogador() -> void:
	var pl := _achar("Player")
	if pl == null:
		return
	if "velocity" in pl:
		pl.velocity = Vector2.ZERO
	if "trava_input" in pl and pl.trava_input < 0.1:
		pl.trava_input = 0.1


func _achar(nome: String) -> Node:
	if _jogo and _jogo.has_node(nome):
		return _jogo.get_node(nome)
	return _raiz.get_node_or_null(nome)


func _process(delta: float) -> void:
	_tempo_tela += delta

	# O destaque da tela de fases precisa chegar à camada de desenho TODO
	# frame, não só na troca de tela.
	#
	# Este era o bug relatado: fase_escolhida mudava no gerenciador quando o
	# jogador apertava ↓, mas a camada só era atualizada em _aplicar_estado(),
	# que roda apenas em ir_para(). Resultado: a seleção mudava no código e a
	# tela seguia mostrando a FASE 1 em destaque — o jogador apertava Enter
	# sem nunca ter visto outra opção e caía sempre na primeira fase.
	if _camada_ui:
		_camada_ui.fase_escolhida = fase_escolhida
		_camada_ui.opcao_pausa = opcao_pausa
		_camada_ui.mostrar_habilidades = mostrar_habilidades

	# Trava de transição: nenhuma ação de tela é aceita nos primeiros 0,25 s
	# depois de uma troca. É o que impede o toque que confirmou o menu de
	# chegar ao jogo no mesmo toque.
	if _trava_transicao > 0.0:
		_trava_transicao = maxf(_trava_transicao - delta, 0.0)
		return

	# MOUSE: passar por cima seleciona, clicar confirma.
	# IMPORTANTE: este bloco já esteve fora do match e confirmava com
	# ui_accept — que é a MESMA tecla da esquiva. Era ele que continuava
	# fazendo a Luma esquivar ao entrar no jogo, mesmo depois de eu trocar
	# a confirmação do menu para Enter.
	if _camada_ui and _camada_ui.has_method("opcao_no_ponto") \
			and tela_atual in [TELA_MENU, TELA_DERROTA, TELA_VITORIA, TELA_FASES]:
		var ponto := _camada_ui.get_viewport().get_mouse_position()
		var sob: int = _camada_ui.opcao_no_ponto(ponto)
		if sob >= 0:
			_aplicar_hover(sob)
			if _clique():
				_confirmar(sob)
				return

	match tela_atual:
		TELA_ABERTURA:
			if Input.is_action_just_pressed("ui_accept"):
				_avancar_abertura()
			elif Input.is_action_just_pressed("ui_cancel"):
				_pular_abertura()
		TELA_FASES:
			# A Luma continua no mundo por baixo desta tela. Sem congelar o
			# movimento, as setas que navegam a lista também faziam ela andar —
			# e a fase abria com a onça já longe do ponto de partida.
			_parar_jogador()
			_navegar_fases()
			if _confirmou():
				_entrar_na_fase(fase_escolhida + 1)
			elif Input.is_action_just_pressed("ui_cancel"):
				ir_para(TELA_MENU)
		TELA_MENU:
			_parar_jogador()
			_navegar_menu()
			# ESPAÇO NÃO confirma aqui: dodge_roll usa Espaço (TDE1, seção 5.2),
			# e a ação "ui_accept" do Godot também. Confirmar com Espaço fazia o
			# mesmo toque iniciar o jogo E disparar a esquiva da Luma.
			# Confirma com Enter, E ou clique.
			if _confirmou():
				acao_menu("jogar" if _camada_ui.opcao_menu == 0
						else ("habilidades" if _camada_ui.opcao_menu == 1
						else "fases"))
			elif Input.is_action_just_pressed("toggle_skills"):
				acao_menu("habilidades")
		TELA_GAMEPLAY:
			var tab_g: bool = Input.is_action_pressed("toggle_skills")
			if tab_g and not _tab_antes:
				_tab_antes = true
				abrir_pausa()
				return
			_tab_antes = tab_g
		TELA_PAINEL:
			_parar_jogador()
			_navegar_pausa()
			# Tab ou Esc fecham direto: sair da pausa não deveria exigir
			# navegar até "continuar".
			var tab: bool = Input.is_action_pressed("toggle_skills")
			var esc: bool = Input.is_action_pressed("ui_cancel")
			if (tab and not _tab_antes) or (esc and not _esc_antes):
				_esc_antes = esc
				_tab_antes = tab
				ir_para(TELA_GAMEPLAY)
				return
			_esc_antes = esc
			_tab_antes = tab
			if _confirmou():
				acao_pausa(MENU_PAUSA[opcao_pausa])
		TELA_DERROTA:
			_navegar_vertical("opcao_derrota", 2)
			if _confirmou():
				acao_derrota("tentar" if _camada_ui.opcao_derrota == 0 else "menu")
			elif Input.is_action_just_pressed("ui_cancel"):
				acao_derrota("menu")
		TELA_VITORIA:
			# Quem controla é o Control dos créditos: ele segura o Enter para
			# acelerar o letreiro e só pede o menu quando acaba. Aqui nada a
			# fazer, senão o jogador pularia a cena sem ler.
			_parar_jogador()
		TELA_ABERTURA_FASE:
			# Quem fecha é o próprio Control, que emite `terminou`.
			_parar_jogador()
		TELA_APRENDIZADO:
			# Aceita Espaço aqui: nesta tela Luma não se move, então a
			# esquiva não pode ser disparada pelo mesmo toque.
			if _confirmou() or Input.is_action_just_pressed("ui_accept"):
				concluir_aprendizado()


# ------------------------------------------------------------ transições

## Avança um quadro da abertura — chamável pelo teste e por qualquer botão.
func avancar_abertura() -> void:
	_avancar_abertura()


## Abre a abertura de uma fase (imagem + legenda) antes de jogar.
##
## Por que antes e não durante: a legenda diz o que importa NAQUELA fase. Se
## aparecesse depois de o jogador já ter apanhado, seria informação atrasada.
func abrir_abertura_fase(numero: int) -> void:
	var dados = load("res://scripts/game/aberturas.gd").de(numero)
	# O nó com script é "IntroFase/Tela" (Control); "IntroFase" é o
	# CanvasLayer que só controla visibilidade e camada. Atribuir os dados no
	# CanvasLayer falhava em silêncio (propriedade inexistente) e a abertura
	# aparecia sem título, sem legenda e sem imagem.
	var intro := _raiz.get_node_or_null("IntroFase/Tela")
	if intro == null:
		# sem o nó não há o que mostrar: entra direto no jogo
		ir_para(TELA_GAMEPLAY)
		return
	if intro.has_method("preparar"):
		intro.preparar()
	intro.titulo = dados.get("titulo", "")
	intro.legenda = dados.get("legenda", "")
	var caminho: String = dados.get("imagem", "")
	if caminho != "" and ResourceLoader.exists(caminho):
		intro.imagem = load(caminho)
	else:
		intro.imagem = null
	_abertura_fase_pendente = numero
	ir_para(TELA_ABERTURA_FASE)


## Chamado quando o jogador confirma a abertura.
func concluir_abertura_fase() -> void:
	if tela_atual != TELA_ABERTURA_FASE:
		return
	var numero: int = clampi(_abertura_fase_pendente, 1, TOTAL_FASES)
	_aplicar_fase(numero)
	_iniciar_jogo()


## Monta o mundo da fase e libera as habilidades que ela exige.
func _aplicar_fase(numero: int) -> void:
	var p: Node = get_tree().root.get_node_or_null("Progressao")
	if p:
		p.ir_para_fase(numero)
		if numero >= 1:
			p.desbloquear("nado")
		if numero >= 2:
			p.desbloquear("camuflagem")
			p.desbloquear("esquiva")
	var ctrl := _achar("Controlador")
	if ctrl and ctrl.has_method("_ao_mudar_fase"):
		ctrl._ao_mudar_fase(numero)


## Abre a pausa no menu de opções (não direto nas habilidades).
func abrir_pausa() -> void:
	if tela_atual in [TELA_GAMEPLAY, TELA_MENU]:
		opcao_pausa = 0
		mostrar_habilidades = false
		ir_para(TELA_PAINEL)


func abrir_painel() -> void:
	# Mantido para quem já chamava: abre direto nas habilidades.
	if tela_atual == TELA_GAMEPLAY or tela_atual == TELA_MENU:
		mostrar_habilidades = true
		ir_para(TELA_PAINEL)


func fechar_painel() -> void:
	if tela_atual == TELA_PAINEL:
		ir_para(TELA_GAMEPLAY)


## Abre a cena de aprendizado de uma habilidade (E13, seção 4.4).
##
## Por que uma tela e não uma notificação: a progressão do TDE1 é narrativa.
## O desbloqueio acontece porque Luma LEMBROU de algo, e uma memória merece
## a tela inteira — de outro modo o jogador só vê um ícone novo no painel e
## não sabe o que mudou no mundo.
func mostrar_aprendizado(habilidade: String) -> void:
	if tela_atual == TELA_APRENDIZADO:
		return
	habilidade_aprendida = habilidade
	_voltar_para = TELA_GAMEPLAY if tela_atual == TELA_GAMEPLAY else tela_atual
	ir_para(TELA_APRENDIZADO)


## Confirma a cena de aprendizado: desbloqueia de fato e volta ao jogo.
func concluir_aprendizado() -> void:
	if tela_atual != TELA_APRENDIZADO:
		return
	_p().desbloquear(habilidade_aprendida)
	habilidade_aprendida = ""
	ir_para(TELA_GAMEPLAY)


func ir_para(nova: String) -> void:
	tela_atual = nova
	_tempo_tela = 0.0
	_trava_transicao = TRAVA_TRANSICAO
	_aplicar_estado()
	tela_trocada.emit(nova)


func _aplicar_estado() -> void:
	# O motor pausa no painel e nas telas de resultado: é o que o documento
	# pede ("pausa árvore de nós", "desativa processamento de input").
	var pausar := tela_atual in [TELA_PAINEL, TELA_DERROTA, TELA_VITORIA,
			TELA_APRENDIZADO, TELA_FASES, TELA_ABERTURA_FASE]
	# Pausa só o conteúdo do jogo. get_tree().paused = true congelaria a
	# própria UI e o gerenciador, e o jogador não conseguiria sair da tela.
	if _jogo:
		_jogo.process_mode = (Node.PROCESS_MODE_DISABLED if pausar
				else Node.PROCESS_MODE_INHERIT)

	if _jogo:
		_jogo.visible = tela_atual in [TELA_GAMEPLAY, TELA_PAINEL, TELA_DERROTA, TELA_VITORIA]

	if _camada_ui and _camada_ui.has_method("mostrar_tela"):
		_camada_ui.mostrar_tela(tela_atual)

	# a abertura de fase é um Control próprio, sobre tudo
	var intro := _raiz.get_node_or_null("IntroFase")
	if intro:
		intro.visible = tela_atual == TELA_ABERTURA_FASE

	# a cena de créditos cobre tudo na vitória
	var cred := _raiz.get_node_or_null("Creditos")
	if cred:
		cred.visible = tela_atual == TELA_VITORIA

	if _camada_ui is CanvasLayer:
		_camada_ui.habilidade = habilidade_aprendida
		_camada_ui.fase_escolhida = fase_escolhida
		_camada_ui.opcao_pausa = opcao_pausa
		_camada_ui.mostrar_habilidades = mostrar_habilidades


func _avancar_abertura() -> void:
	quadro_abertura += 1
	if quadro_abertura >= QUADROS_ABERTURA:
		_pular_abertura()
	elif _camada_ui and _camada_ui.has_method("quadro_abertura"):
		_camada_ui.quadro_abertura(quadro_abertura)


func _pular_abertura() -> void:
	abertura_ja_vista = true
	ir_para(TELA_MENU)


# ------------------------------------------------------------ ações

func acao_menu(qual: String) -> void:
	match qual:
		"jogar":
			_iniciar_jogo()
		"habilidades":
			ir_para(TELA_PAINEL)
		"fases":
			abrir_fases()


func _iniciar_jogo() -> void:
	# A transição vem de um toque. Sem esta trava, o mesmo toque que confirmou
	# o menu chegaria ao Player no primeiro frame e a Luma sairia esquivando.
	var pl_trava := _achar("Player")
	if pl_trava and "trava_input" in pl_trava:
		pl_trava.trava_input = 0.45

	var pl := _achar("Player")
	if pl:
		# checkpoint (meio da fase) tem prioridade; senão, o início da fase.
		# Sem o segundo caso, "continuar" e "recomeçar" ficavam iguais: a
		# Luma voltava no lugar onde o jogador parou.
		var destino: Vector2 = checkpoint
		if destino == Vector2.ZERO:
			destino = _ponto_inicial_da_fase()
		if destino != Vector2.ZERO:
			pl.global_position = destino
	# garante vida e fôlego cheios ao entrar
	if pl:
		var vitais := pl.get_node_or_null("Vitals")
		if vitais:
			vitais.vida = vitais.vida_maxima
			vitais.folego = vitais.folego_maximo
			vitais.emitir_tudo()
			if "presa" in pl:
				pl.presa = false
	ir_para(TELA_GAMEPLAY)


## Onde começa a fase ativa, segundo o próprio nó da fase.
func _ponto_inicial_da_fase() -> Vector2:
	var ctrl := _achar("Controlador")
	if ctrl and ctrl.has_method("fase_ativa"):
		var f: Node = ctrl.fase_ativa()
		if f and "ponto_inicial" in f:
			return f.ponto_inicial
	return Vector2.ZERO


func acao_derrota(qual: String) -> void:
	match qual:
		"tentar":
			_iniciar_jogo()
		"menu":
			ir_para(TELA_MENU)


## O letreiro terminou e o jogador confirmou: volta ao menu.
func _ao_pedir_menu_nos_creditos() -> void:
	acao_vitoria("menu")


func acao_vitoria(qual: String) -> void:
	if qual == "menu":
		ir_para(TELA_MENU)


func _ao_morrer() -> void:
	if tela_atual == TELA_GAMEPLAY:
		ir_para(TELA_DERROTA)


## Chamado quando o chefe final cai (seção 4.7: "Derrota do Colosso").
##
## Por que preparar a cena aqui: o nó dos créditos é reaproveitado (não é
## recriado), então precisa começar do topo. Sem o reset, uma segunda vitória
## abriria o letreiro já no fim.
func vencer() -> void:
	if tela_atual != TELA_GAMEPLAY:
		return
	var tela := _raiz.get_node_or_null("Creditos/Tela")
	if tela:
		if tela.imagem == null:
			var caminho := "res://assets/vitoria/creditos.jpg"
			if ResourceLoader.exists(caminho):
				tela.imagem = load(caminho)
		if tela.has_method("preparar"):
			tela.preparar()
	ir_para(TELA_VITORIA)


func definir_checkpoint(posicao: Vector2) -> void:
	checkpoint = posicao
