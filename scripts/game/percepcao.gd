extends RefCounted
## Percepção dos inimigos: quem consegue perceber Luma (E13b)
##
## Existe porque a camuflagem estava furada de forma silenciosa: só a
## SENTINELA perguntava `camuflada`. Todo inimigo novo (peixe elétrico,
## cardume, ariranha, capivara) e os dois chefes atacavam uma Luma invisível,
## porque cada um foi escrito olhando só a posição.
##
## A correção não é repetir o `if` camuflada em cinco arquivos: é uma regra
## ÚNICA que todos consultam. Repetir a regra garante que o sexto inimigo
## nasça com o mesmo bug.
##
## A regra, e por que ela tem duas respostas:
##
##   pode_ver()   -> comum: NÃO vê uma Luma camuflada. É o que a habilidade
##                   promete e o que o jogador comprou gastando fôlego.
##
##   pode_mirar() -> chefe: não vê, mas SENTE. Ele ataca o último lugar onde
##                   ela estava. Duas razões: um chefe que ficasse cego por
##                   completo viraria uma luta decorada (sumir, bater, sumir),
##                   e a ficção sustenta — o Colosso é um animal grande que
##                   percebe vibração na água, não só imagem.
##
## O resultado prático da diferença: a camuflagem É uma resposta contra
## inimigo comum (ele perde você de vez) e é uma ferramenta contra chefe
## (você ganha reposicionamento, não invulnerabilidade).


## Verdadeiro se Luma está camuflada agora.
static func camuflada(alvo: Node) -> bool:
	if alvo == null:
		return false
	var camu := alvo.get_node_or_null("Camuflagem")
	return camu != null and camu.get("camuflada") == true


## Um inimigo comum percebe o alvo? Camuflada = invisível.
static func pode_ver(alvo: Node) -> bool:
	return not camuflada(alvo)


## Um chefe percebe o alvo o bastante para MIRAR? Sempre sim, mas quando
## camuflada ele mira onde ela estava (ver `ultima_posicao`).
static func pode_mirar(alvo: Node) -> bool:
	return alvo != null


## Devolve a posição que o inimigo deve usar como mira.
##
## Camuflada, o chefe usa a última posição conhecida — que o chamador guarda.
## O efeito é o golpe cair atrás de quem se moveu.
static func posicao_mira(alvo: Node, ultima_conhecida: Vector2) -> Vector2:
	if alvo == null:
		return ultima_conhecida
	if camuflada(alvo):
		return ultima_conhecida
	return alvo.global_position
