extends RefCounted
## Abertura de cada fase (E15): imagem + legenda.
##
## Onde vive o texto: aqui, e não no nó da fase. A abertura é conteúdo
## narrativo, muda quando a história muda, e um arquivo só evita que a
## legenda da fase 1 fique enterrada dentro de fase1.gd.

const ABERTURAS := {
	1: {
		"imagem": "res://assets/intro/fase1_abertura.jpg",
		"titulo": "AS MARGENS DO RIO",
		"legenda": "A cheia levou o resto da ninhada. Luma aprendeu cedo que a "
				+ "água dá e tira — mas ainda não sabe atravessá-la. Siga as marcas: "
				+ "elas apontam para o único lugar seguro do igarapé. Pare, e o faro "
				+ "faz o resto.",
	},
	2: {
		"imagem": "res://assets/intro/fase2_abertura.jpg",
		"titulo": "A MATA DOS GALHOS",
		"legenda": "Uma pedra no meio da mata tem o formato da cabeça de sua mãe. "
				+ "Luma conhece essa forma de memória, não de vista. Os bichos daqui "
				+ "não caçam por fome — defendem território. Desviar é mais sábio que "
				+ "morder; e o que a mãe ensinou ainda está guardado na pedra.",
	},
	3: {
		"imagem": "",
		"titulo": "O GRANDE LAGO",
		"legenda": "O Colosso tomou o lago e o remanso secou. A água profunda é o "
				+ "território dele — só as raízes dão passagem. Uma sombra na superfície "
				+ "é tudo o que você terá antes do golpe: fique onde há chão, e não "
				+ "espere ver para onde ele vai.",
	},
}


static func de(fase: int) -> Dictionary:
	return ABERTURAS.get(fase, ABERTURAS[1])


static func tem_imagem(fase: int) -> bool:
	var d := de(fase)
	var caminho: String = d.get("imagem", "")
	return caminho != "" and ResourceLoader.exists(caminho)
