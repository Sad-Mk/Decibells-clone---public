extends PanelContainer


func configurar(naipe: String, figura: bool, quantidade: int, textura: Texture2D, descricao: String) -> void:
	tooltip_text = descricao
	$Arte.texture = textura
	$Arte.visible = textura != null
	$Placeholder.visible = textura == null
	$Placeholder/Naipe.text = {"paus": "♣", "copas": "♥", "espadas": "♠", "ouros": "♦"}[naipe]
	$Placeholder/Naipe.modulate = Color(0.85, 0.18, 0.2) if naipe in ["copas", "ouros"] else Color(0.1, 0.15, 0.23)
	$Placeholder/Tipo.text = "F" if figura else "N"
	$Quantidade.text = "×%d" % quantidade
	$Quantidade.visible = quantidade > 1
