class_name ItemLoja
extends Resource
## Cadastro visual e parâmetros dos efeitos já implementados.

@export var id_item: StringName
@export var nome: String = ""
@export_multiline var descricao: String = ""
@export_range(0, 1000000, 1) var preco: int = 0
@export_multiline var efeitos_descricao: String = ""
@export var sprite_frames: SpriteFrames
@export var animacao: StringName = &"default"

@export_group("Efeitos da Vitrola")
@export var criar_vitrola_por_sala: bool = false
@export_range(0.0, 1000.0, 0.5) var dano_vitrola_por_segundo: float = 0.0
@export_range(0.0, 1000.0, 0.5) var dano_vitrola_por_copia_extra: float = 0.0
@export_range(1, 1000, 1) var golpes_vitrola: int = 3
@export_range(0, 1000, 1) var golpes_vitrola_por_copia_extra: int = 1
@export_range(0.0, 1000.0, 1.0) var aumento_raio_vitrola_por_copia_percentual: float = 30.0
@export_range(1.0, 10.0, 0.1) var multiplicador_atracao_vitrola: float = 2.2

@export_group("Efeitos do Espelho")
@export var criar_espelhos_por_sala: bool = false
@export var reducoes_espelho: PackedFloat32Array = PackedFloat32Array([70.0, 60.0, 50.0, 40.0, 30.0, 20.0])
@export_range(0.0, 10.0, 0.1) var velocidade_espelho: float = 2.0

@export_group("Efeitos do Baralho")
@export var sortear_cartas_por_sala: bool = false
@export_range(0.0, 10.0, 0.05) var baralho_reducao_dash: float = 0.0
@export_range(0.0, 10.0, 0.05) var baralho_reducao_dash_figura: float = 0.0
@export_range(0.0, 10000.0, 0.5) var baralho_cura: float = 0.0
@export_range(0.0, 10000.0, 0.5) var baralho_cura_figura: float = 0.0
@export_range(0.0, 10000.0, 0.5) var baralho_dano: float = 0.0
@export_range(0.0, 10000.0, 0.5) var baralho_dano_figura: float = 0.0
@export_range(0.0, 100.0, 0.5) var baralho_chance_dinheiro_percentual: float = 0.0
@export_range(0.0, 100.0, 0.5) var baralho_chance_dinheiro_figura_percentual: float = 0.0

@export_group("Efeitos de cura")
## Cura fixa da compra; não recebe o próprio bônus de cura.
@export_range(0.0, 10000.0, 0.5) var cura_ao_comprar: float = 0.0
## Bônus aditivo por cópia no inventário, válido para curas posteriores.
@export_range(0.0, 1000.0, 0.5) var bonus_cura_recebida_percentual: float = 0.0

@export_group("Efeitos do Dash")
@export_range(0.0, 10000.0, 0.5) var dano_dash: float = 0.0
@export_range(0.0, 10000.0, 0.5) var dano_dash_por_copia_extra: float = 0.0

@export_group("Efeitos do Trompete")
## Deslocamento em unidades do mundo, limitado pelas colisões do inimigo.
@export_range(0.0, 10.0, 0.05) var recuo_trompete: float = 0.0
@export_range(0.0, 10.0, 0.05) var recuo_trompete_por_copia_extra: float = 0.0
@export_range(0.0, 100.0, 0.5) var lentidao_trompete_percentual: float = 0.0
@export_range(0.0, 100.0, 0.5) var lentidao_trompete_por_copia_extra_percentual: float = 0.0
## Duração fixa, independentemente da quantidade de cópias.
@export_range(0.0, 10.0, 0.05) var duracao_lentidao_trompete: float = 0.0

@export_group("Efeitos do Pandeiro")
@export var repetir_onda_pandeiro: bool = false
@export_range(0.0, 100.0, 0.5) var reducao_dano_onda_percentual: float = 30.0
@export_range(0.0, 99.0, 0.5) var reducao_raio_onda_percentual: float = 30.0
@export_range(0.0, 100.0, 0.5) var reducao_penalidade_onda_por_copia: float = 6.0
@export_range(0.0, 10.0, 0.01) var intervalo_onda_pandeiro: float = 0.15

@export_group("Efeitos do Violino")
@export_range(0.0, 100.0, 0.1) var duracao_perseguicao_violino: float = 0.0
@export_range(0.0, 10.0, 0.1) var duracao_perseguicao_por_copia_extra: float = 0.0
## Limite angular; cópias aumentam somente o tempo da perseguição.
@export_range(0.0, 360.0, 5.0) var curva_violino_graus_por_segundo: float = 90.0


func _init(id_inicial: StringName = &"", nome_inicial: String = "") -> void:
	id_item = id_inicial
	nome = nome_inicial
	resource_name = nome_inicial


func obter_icone() -> Texture2D:
	if sprite_frames == null:
		return null
	# A loja aceita recursos com outra animação (por exemplo, "default").
	# Inventário, debug e saves precisam resolver o mesmo recurso visual.
	var candidatas: Array[StringName] = [animacao]
	for nome in sprite_frames.get_animation_names():
		if StringName(nome) not in candidatas:
			candidatas.append(StringName(nome))
	for nome in candidatas:
		if not sprite_frames.has_animation(nome):
			continue
		for indice in range(sprite_frames.get_frame_count(nome)):
			var textura: Texture2D = sprite_frames.get_frame_texture(nome, indice)
			if textura != null:
				return textura
	return null


func obter_descricao_efeitos() -> String:
	var partes: Array[String] = []
	if criar_vitrola_por_sala:
		partes.append("Cria uma Vitrola por sala: %s de dano/s no raio do Pandeiro e atração de %s vezes esse raio. Resiste a %d golpes." % [_formatar_valor(dano_vitrola_por_segundo), _formatar_valor(multiplicador_atracao_vitrola), golpes_vitrola])
		partes.append("Por cópia extra: +%s de dano/s, +%d golpe e +%s%% nos raios." % [_formatar_valor(dano_vitrola_por_copia_extra), golpes_vitrola_por_copia_extra, _formatar_valor(aumento_raio_vitrola_por_copia_percentual)])
		partes.append("Atrai inimigos sem foco em Sonata; chefes e mini-chefes ignoram a atração. Acertá-los devolve o foco a Sonata.")
	if criar_espelhos_por_sala:
		var etapas: Array[String] = []
		for reducao in reducoes_espelho:
			etapas.append(_formatar_valor(clampf(reducao, 20.0, 100.0)) + "%")
		partes.append("Cria um espelho que rebate pela sala e repete seus ataques na direção oposta, incluindo Parche, Resina e bônus de ataque.")
		partes.append("Redução de dano e alcance/tamanho por cópia: %s. Depois inicia outro espelho; a redução nunca fica abaixo de 20%%." % " / ".join(etapas))
	if sortear_cartas_por_sala:
		partes.append("Uma carta por cópia ao entrar em outra sala. Valores comuns / figuras:")
		partes.append("Paus: -%s / -%s s na recarga do Dash." % [_formatar_valor(baralho_reducao_dash), _formatar_valor(baralho_reducao_dash_figura)])
		partes.append("Copas: cura %s / %s HP." % [_formatar_valor(baralho_cura), _formatar_valor(baralho_cura_figura)])
		partes.append("Espadas: +%s / +%s de dano." % [_formatar_valor(baralho_dano), _formatar_valor(baralho_dano_figura)])
		partes.append("Ouros: +%s / +%s pontos percentuais na chance de dinheiro (até 100%%)." % [_formatar_valor(baralho_chance_dinheiro_percentual), _formatar_valor(baralho_chance_dinheiro_figura_percentual)])
		partes.append("Figuras: Dama, Coringa e Rei. Bônus até trocar de sala.")
	if cura_ao_comprar > 0.0:
		partes.append("Restaura %s HP ao comprar." % _formatar_valor(cura_ao_comprar))
	if bonus_cura_recebida_percentual > 0.0:
		partes.append("Aumenta a cura recebida em %s%% por cópia durante a partida." % _formatar_valor(bonus_cura_recebida_percentual))
	if dano_dash > 0.0:
		partes.append("Colidir com um inimigo durante o Dash causa %s de dano, uma vez por inimigo em cada Dash." % _formatar_valor(dano_dash))
		if dano_dash_por_copia_extra > 0.0:
			partes.append("Cada cópia adicional soma %s de dano." % _formatar_valor(dano_dash_por_copia_extra))
	if recuo_trompete > 0.0 or lentidao_trompete_percentual > 0.0:
		partes.append("O Trompete empurra %s unidades e aplica %s%% de lentidão por %s s ao acertar." % [_formatar_valor(recuo_trompete), _formatar_valor(lentidao_trompete_percentual), _formatar_valor(duracao_lentidao_trompete)])
		partes.append("Por cópia extra: +%s de recuo e +%s pontos percentuais de lentidão, até 100%%. Duração fixa." % [_formatar_valor(recuo_trompete_por_copia_extra), _formatar_valor(lentidao_trompete_por_copia_extra_percentual)])
		partes.append("Chefes são imunes; mini-chefes recebem metade da intensidade.")
	if repetir_onda_pandeiro:
		partes.append("O Pandeiro repete a onda após %s s, com %s%% menos dano e raio %s%% menor." % [_formatar_valor(intervalo_onda_pandeiro), _formatar_valor(reducao_dano_onda_percentual), _formatar_valor(reducao_raio_onda_percentual)])
		partes.append("Cada cópia extra reduz a penalidade em %s pontos percentuais, até a segunda onda causar 100%% do dano original." % _formatar_valor(reducao_penalidade_onda_por_copia))
		partes.append("Mantém o alcance e o acerto rítmico, sem gastar fôlego extra.")
	if duracao_perseguicao_violino > 0.0:
		partes.append("Os tiros do Violino seguem levemente o inimigo mais próximo por %s s após o disparo." % _formatar_valor(duracao_perseguicao_violino))
		partes.append("Cada cópia extra soma %s s de perseguição. Depois, o tiro segue reto, mantendo dano, velocidade e alcance." % _formatar_valor(duracao_perseguicao_por_copia_extra))
	if partes.is_empty():
		return efeitos_descricao
	return " ".join(partes)


func _formatar_valor(valor: float) -> String:
	if is_equal_approx(valor, roundf(valor)):
		return str(roundi(valor))
	return ("%.2f" % valor).replace(".", ",")
