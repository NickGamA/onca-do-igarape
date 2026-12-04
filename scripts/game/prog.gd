extends RefCounted
## Acesso à progressão sem depender do identificador global do autoload.
##
## Por que não usar `Progressao.tem("nado")` direto: o nome do autoload só
## existe quando o Godot registra os autoloads, o que acontece no F5 mas NÃO
## quando o projeto roda um script de teste com `-s`. Nesse modo o compilador
## não conhece o nome e o script inteiro falha ao compilar — e o sintoma
## aparecia longe, como "Invalid access to property 'ocupado'".
##
## Buscar o nó pelo nome custa um get_node por chamada, o que é irrelevante
## (é uma consulta a um filho do root) e funciona nos dois modos.

static func no(arvore: SceneTree) -> Node:
	if arvore == null:
		return null
	return arvore.root.get_node_or_null("Progressao")


static func tem(arvore: SceneTree, habilidade: String) -> bool:
	var p := no(arvore)
	return p != null and p.tem(habilidade)


static func desbloquear(arvore: SceneTree, habilidade: String) -> bool:
	var p := no(arvore)
	return p != null and p.desbloquear(habilidade)
