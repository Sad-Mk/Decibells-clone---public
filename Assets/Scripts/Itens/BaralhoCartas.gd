class_name BaralhoCartas
extends RefCounted
## Estado por entrada de sala, salvo com a partida. Não altera atributos-base.

const NAIPES: Array[String] = ["paus", "copas", "espadas", "ouros"]
const VALORES: Array[String] = ["Ás", "2", "3", "4", "5", "6", "7", "8", "9", "10", "Dama", "Coringa", "Rei"]


static func criar_carta(indice: int) -> Dictionary:
	if indice < 0 or indice >= 52:
		return {}
	var item: ItemLoja = InventarioManager.CATALOGO.obter_item(&"baralho_cartas")
	if item == null or not item.sortear_cartas_por_sala:
		return {}
	var figura: bool = indice % 13 >= 10
	var naipe: String = NAIPES[floori(float(indice) / 13.0)]
	var carta: Dictionary = {
		"indice": indice, "naipe": naipe, "valor": VALORES[indice % 13], "figura": figura,
		"reducao_dash": 0.0, "cura": 0.0, "dano": 0.0, "chance_dinheiro": 0.0,
		"cura_recebida": 0.0,
	}
	match naipe:
		"paus":
			carta["reducao_dash"] = maxf(0.0, item.baralho_reducao_dash_figura if figura else item.baralho_reducao_dash)
		"copas":
			carta["cura"] = maxf(0.0, item.baralho_cura_figura if figura else item.baralho_cura)
		"espadas":
			carta["dano"] = maxf(0.0, item.baralho_dano_figura if figura else item.baralho_dano)
		"ouros":
			carta["chance_dinheiro"] = maxf(0.0, item.baralho_chance_dinheiro_figura_percentual if figura else item.baralho_chance_dinheiro_percentual)
	return carta


static func sortear_cartas(quantidade: int, rng: RandomNumberGenerator = null) -> Array[Dictionary]:
	var cartas: Array[Dictionary] = []
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	for indice in range(maxi(0, quantidade)):
		var carta: Dictionary = criar_carta(rng.randi_range(0, 51))
		if not carta.is_empty():
			cartas.append(carta)
	return cartas


static func entrar_sala(id_sala: String, jogador: Node3D, rng: RandomNumberGenerator = null, forcar: bool = false) -> bool:
	if id_sala.is_empty() or not is_instance_valid(jogador) or not jogador.is_inside_tree():
		return false
	if jogador.is_queued_for_deletion() or jogador.get("morto") == true:
		return false
	var chave: String = _prefixo_sala() + id_sala
	if not forcar and str(_estado_atual().get("chave_sala", "")) == chave:
		return false
	var cartas: Array[Dictionary] = sortear_cartas(InventarioManager.obter_quantidade(&"baralho_cartas"), rng)
	var estado: Dictionary = {"chave_sala": chave, "cartas": cartas, "reducao_dash": 0.0, "dano": 0.0, "chance_dinheiro": 0.0}
	for carta in cartas:
		estado["reducao_dash"] += float(carta["reducao_dash"])
		estado["dano"] += float(carta["dano"])
		estado["chance_dinheiro"] += float(carta["chance_dinheiro"])
		if float(carta["cura"]) > 0.0:
			carta["cura_recebida"] = InventarioManager.curar_jogador(float(carta["cura"]))
	var valor_run: Variant = Global.save_data.get("run", {})
	var run: Dictionary = valor_run if valor_run is Dictionary else {}
	run["baralho"] = estado
	Global.save_data["run"] = run
	# Carregar a mesma chave apenas restaura os dados; não emite outra ativação.
	if not cartas.is_empty():
		InventarioManager.baralho_ativado.emit(cartas.duplicate(true))
	return true


static func obter_cartas() -> Array[Dictionary]:
	var cartas: Array[Dictionary] = []
	var valor: Variant = _estado_atual().get("cartas", [])
	if valor is Array:
		for carta in valor:
			if carta is Dictionary:
				var copia: Dictionary = carta.duplicate(true)
				# JSON lê números como float; a interface recebe sempre um índice inteiro.
				copia["indice"] = int(copia.get("indice", -1))
				cartas.append(copia)
	return cartas


static func obter_bonus_dash() -> float:
	return maxf(0.0, float(_estado_atual().get("reducao_dash", 0.0)))


static func obter_bonus_dano() -> float:
	return maxf(0.0, float(_estado_atual().get("dano", 0.0)))


static func obter_bonus_dinheiro() -> float:
	return maxf(0.0, float(_estado_atual().get("chance_dinheiro", 0.0)))


static func _prefixo_sala() -> String:
	var valor_run: Variant = Global.save_data.get("run", {})
	var run: Dictionary = valor_run if valor_run is Dictionary else {}
	var valor_andar: Variant = run.get("andar", {})
	var andar: Dictionary = valor_andar if valor_andar is Dictionary else {}
	return "%s:%d:" % [str(run.get("seed", 0)), int(andar.get("numero", 1))]


static func _estado_atual() -> Dictionary:
	var valor_run: Variant = Global.save_data.get("run", {})
	if not valor_run is Dictionary:
		return {}
	var estado: Variant = valor_run.get("baralho", {})
	if not estado is Dictionary or not str(estado.get("chave_sala", "")).begins_with(_prefixo_sala()):
		return {}
	return estado
