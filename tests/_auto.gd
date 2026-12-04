extends RefCounted
## Instala o autoload Progressao quando o teste roda com -s.
##
## Por que isto existe: rodando um script com `-s`, o Godot NÃO instancia os
## autoloads do project.godot — o root fica vazio. No F5 eles existem. Sem
## este helper, todo teste que toca a progressão falha ao compilar.

static func instalar(arvore: SceneTree) -> Node:
	var existente = arvore.root.get_node_or_null("Progressao")
	if existente != null:
		return existente
	var p = load("res://scripts/game/progressao.gd").new()
	p.name = "Progressao"
	arvore.root.add_child(p)
	return p


## Instala E libera todas as habilidades.
##
## Os testes das etapas E05..E10 testam MECÂNICAS (combate, esquiva, natação,
## chefes) e foram escritos quando nada era bloqueado. A progressão da E13
## bloqueia esquiva e natação no começo do jogo — o que é correto no jogo e
## muda a premissa desses testes. Liberar tudo aqui mantém cada teste medindo
## a mecânica que ele existe para medir, sem afrouxar a asserção. O
## bloqueio em si tem teste próprio (test_e13).
static func instalar_e_liberar_tudo(arvore: SceneTree) -> Node:
	var p = instalar(arvore)
	for h in ["faro", "nado", "camuflagem", "esquiva"]:
		p.desbloquear(h)
	return p
