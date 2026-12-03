extends Node
## Guarda IDs no save; os recursos visuais são resolvidos pelo catálogo atual.

signal inventario_alterado
## Dados da ativação disponíveis para os futuros efeitos visuais.
signal baralho_ativado(cartas: Array[Dictionary])

enum ResultadoCompra {
	SUCESSO,
	SALDO_INSUFICIENTE,
	JA_VENDIDO,
	OFERTA_INVALIDA,
	ERRO_AO_SALVAR,
}

const QUANTIDADE_OFERTAS: int = 4
const CATALOGO: CatalogoItens = preload("res://Assets/Data/Itens/CatalogoItens.tres")


func obter_itens() -> Array[String]:
	var resultado: Array[String] = []
	var inventario: Variant = Global.save_data.get("inventory", {})
	if inventario is Dictionary:
		var itens: Variant = inventario.get("itens", [])
		if itens is Array:
			for id in itens:
				if id is String or id is StringName:
					resultado.append(String(id))
	return resultado


func obter_quantidade(id_item: StringName) -> int:
	var inventario: Variant = Global.save_data.get("inventory", {})
	if not inventario is Dictionary:
		return 0
	var itens: Variant = inventario.get("itens", [])
	return itens.count(String(id_item)) if itens is Array else 0


func obter_multiplicador_cura() -> float:
	var bonus_percentual: float = 0.0
	for item in CATALOGO.itens:
		if item != null and item.bonus_cura_recebida_percentual > 0.0:
			bonus_percentual += obter_quantidade(item.id_item) * item.bonus_cura_recebida_percentual
	return 1.0 + bonus_percentual / 100.0


func obter_dano_dash() -> float:
	var dano: float = 0.0
	for item in CATALOGO.itens:
		if item == null or item.dano_dash <= 0.0:
			continue
		var quantidade: int = obter_quantidade(item.id_item)
		if quantidade > 0:
			dano += item.dano_dash + (quantidade - 1) * maxf(0.0, item.dano_dash_por_copia_extra)
	return dano


func obter_efeito_bocal() -> Dictionary:
	var efeito: Dictionary = {"recuo": 0.0, "lentidao_percentual": 0.0, "duracao": 0.0}
	var quantidade: int = obter_quantidade(&"bocal_ouro")
	var item: ItemLoja = CATALOGO.obter_item(&"bocal_ouro")
	if quantidade <= 0 or item == null:
		return efeito
	var extras: int = quantidade - 1
	efeito["recuo"] = maxf(0.0, item.recuo_trompete + extras * item.recuo_trompete_por_copia_extra)
	efeito["lentidao_percentual"] = clampf(item.lentidao_trompete_percentual + extras * item.lentidao_trompete_por_copia_extra_percentual, 0.0, 100.0)
	efeito["duracao"] = maxf(0.0, item.duracao_lentidao_trompete)
	return efeito


func obter_efeito_parche() -> Dictionary:
	var efeito: Dictionary = {"multiplicador_dano": 0.0, "multiplicador_raio": 0.0, "intervalo": 0.0}
	var quantidade: int = obter_quantidade(&"parche_alta_qualidade")
	var item: ItemLoja = CATALOGO.obter_item(&"parche_alta_qualidade")
	if quantidade <= 0 or item == null or not item.repetir_onda_pandeiro:
		return efeito
	var penalidade: float = clampf(item.reducao_dano_onda_percentual - (quantidade - 1) * maxf(0.0, item.reducao_penalidade_onda_por_copia), 0.0, 100.0)
	efeito["multiplicador_dano"] = 1.0 - penalidade / 100.0
	efeito["multiplicador_raio"] = 1.0 - clampf(item.reducao_raio_onda_percentual, 0.0, 99.0) / 100.0
	efeito["intervalo"] = maxf(0.0, item.intervalo_onda_pandeiro)
	return efeito


func obter_efeito_resina() -> Dictionary:
	var efeito: Dictionary = {"duracao": 0.0, "curva_graus_por_segundo": 0.0}
	var quantidade: int = obter_quantidade(&"resina_breu")
	var item: ItemLoja = CATALOGO.obter_item(&"resina_breu")
	if quantidade <= 0 or item == null:
		return efeito
	efeito["duracao"] = maxf(0.0, item.duracao_perseguicao_violino) + (quantidade - 1) * maxf(0.0, item.duracao_perseguicao_por_copia_extra)
	efeito["curva_graus_por_segundo"] = maxf(0.0, item.curva_violino_graus_por_segundo)
	return efeito


func obter_espelhos() -> Array[float]:
	var fatores: Array[float] = []
	var item: ItemLoja = CATALOGO.obter_item(&"espelho_estranho")
	var quantidade: int = obter_quantidade(&"espelho_estranho")
	if item == null or not item.criar_espelhos_por_sala or item.reducoes_espelho.is_empty():
		return fatores
	var etapas: int = item.reducoes_espelho.size()
	while quantidade > 0:
		var indice: int = mini(quantidade, etapas) - 1
		fatores.append(1.0 - clampf(item.reducoes_espelho[indice], 20.0, 100.0) / 100.0)
		quantidade -= etapas
	return fatores


func obter_efeito_vitrola(quantidade: int = -1) -> Dictionary:
	var efeito: Dictionary = {"dano_por_segundo": 0.0, "golpes": 0, "raio_multiplicador": 1.0, "atracao_multiplicador": 2.2}
	if quantidade < 0:
		quantidade = obter_quantidade(&"vitrola")
	var item: ItemLoja = CATALOGO.obter_item(&"vitrola")
	if quantidade <= 0 or item == null or not item.criar_vitrola_por_sala:
		return efeito
	var extras: int = quantidade - 1
	efeito["dano_por_segundo"] = maxf(0.0, item.dano_vitrola_por_segundo + extras * item.dano_vitrola_por_copia_extra)
	efeito["golpes"] = maxi(1, item.golpes_vitrola + extras * item.golpes_vitrola_por_copia_extra)
	efeito["raio_multiplicador"] = 1.0 + extras * maxf(0.0, item.aumento_raio_vitrola_por_copia_percentual) / 100.0
	efeito["atracao_multiplicador"] = maxf(1.0, item.multiplicador_atracao_vitrola)
	return efeito


func curar_jogador(valor: float, aplicar_bonus: bool = true) -> float:
	if valor <= 0.0:
		return 0.0
	var jogador: Dictionary = Global.save_data.get("player", {})
	var vida: Dictionary = jogador.get("vida", {})
	var maximo: float = maxf(0.0, float(vida.get("max", 0.0)))
	var atual: float = clampf(float(vida.get("atual", 0.0)), 0.0, maximo)
	# Cura não ressuscita nem aumenta o máximo de vida.
	if atual <= 0.0 or atual >= maximo:
		return 0.0
	var quantidade: float = valor * obter_multiplicador_cura() if aplicar_bonus else valor
	var nova_vida: float = minf(maximo, atual + quantidade)
	vida["atual"] = nova_vida
	return nova_vida - atual


func obter_chave_loja() -> String:
	var run: Dictionary = Global.save_data.get("run", {})
	var andar: Dictionary = run.get("andar", {})
	return "%s:%d" % [str(run.get("seed", 0)), int(andar.get("numero", 1))]


func obter_estoque_loja(quantidade: int = -1) -> Dictionary:
	var run: Dictionary = Global.save_data["run"]
	var lojas: Dictionary = run.get("lojas", {})
	var chave: String = obter_chave_loja()
	var ids: Array[String] = CATALOGO.obter_ids()
	var limite: int = mini(ids.size(), QUANTIDADE_OFERTAS if quantidade < 0 else maxi(0, quantidade))
	var estoque: Dictionary = {"ids": [], "comprados": []}
	if lojas.has(chave):
		estoque = (lojas[chave] as Dictionary).duplicate(true)
		# Consultas e compras conservam o estoque salvo. A tela pede explicitamente
		# o número de slots para completar lojas antigas sem trocar suas ofertas.
		if quantidade < 0 or (estoque["ids"] as Array).size() >= limite:
			return estoque
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	if str(run.get("seed", 0)) == "0":
		rng.randomize()
	else:
		rng.seed = chave.hash()
	for indice in range(ids.size() - 1, 0, -1):
		var sorteado: int = rng.randi_range(0, indice)
		var temporario: String = ids[indice]
		ids[indice] = ids[sorteado]
		ids[sorteado] = temporario
	for id in ids:
		if (estoque["ids"] as Array).size() >= limite:
			break
		if not estoque["ids"].has(id) and not estoque["comprados"].has(id):
			estoque["ids"].append(id)
	lojas[chave] = estoque
	run["lojas"] = lojas
	Global.save_data["run"] = run
	return estoque.duplicate(true)


func comprar_item(chave_loja: String, id_item: StringName) -> ResultadoCompra:
	if chave_loja != obter_chave_loja():
		return ResultadoCompra.OFERTA_INVALIDA
	var item: ItemLoja = CATALOGO.obter_item(id_item)
	if item == null or item.preco < 0:
		return ResultadoCompra.OFERTA_INVALIDA
	var estoque: Dictionary = obter_estoque_loja()
	var id: String = String(id_item)
	if not estoque["ids"].has(id):
		return ResultadoCompra.OFERTA_INVALIDA
	if estoque["comprados"].has(id):
		return ResultadoCompra.JA_VENDIDO
	if ProgressionManager.obter_dinheiro() < item.preco:
		return ResultadoCompra.SALDO_INSUFICIENTE

	# A compra inteira é síncrona. A oferta é marcada antes de aceitar outro clique.
	var inventario_anterior: Dictionary = Global.save_data.get("inventory", {}).duplicate(true)
	var estoque_anterior: Dictionary = estoque.duplicate(true)
	var vida_anterior: Dictionary = Global.save_data["player"]["vida"].duplicate(true)
	if item.preco > 0 and not ProgressionManager.gastar_dinheiro(item.preco):
		return ResultadoCompra.SALDO_INSUFICIENTE
	var inventario: Dictionary = inventario_anterior.duplicate(true)
	var itens: Array = inventario.get("itens", [])
	itens.append(id)
	inventario["itens"] = itens
	Global.save_data["inventory"] = inventario
	estoque["comprados"].append(id)
	Global.save_data["run"]["lojas"][chave_loja] = estoque
	# O efeito instantâneo entra no mesmo save da compra, uma única vez.
	curar_jogador(item.cura_ao_comprar, false)

	if Global.current_slot >= 0 and not SaveManager.salvar(Global.current_slot):
		Global.save_data["inventory"] = inventario_anterior
		Global.save_data["run"]["lojas"][chave_loja] = estoque_anterior
		Global.save_data["player"]["vida"] = vida_anterior
		ProgressionManager.adicionar_dinheiro(item.preco)
		return ResultadoCompra.ERRO_AO_SALVAR

	inventario_alterado.emit()
	return ResultadoCompra.SUCESSO
