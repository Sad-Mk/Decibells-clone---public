class_name AjustesDebug
extends RefCounted
## Alterações locais da partida. O fluxo normal de salvar continua responsável pelo save.

const CATEGORIAS: Array[String] = ["folego", "ritmo", "finesse"]


static func definir_item(player: Node3D, id: StringName, quantidade: int) -> bool:
	if not OS.is_debug_build():
		return false
	var item: ItemLoja = InventarioManager.CATALOGO.obter_item(id)
	if item == null:
		return false
	quantidade = maxi(0, quantidade)
	var anterior: int = InventarioManager.obter_quantidade(id)
	if anterior == quantidade:
		return true
	var valor: Variant = Global.save_data.get("inventory", {})
	var inventario: Dictionary = valor.duplicate(true) if valor is Dictionary else {}
	var existentes: Variant = inventario.get("itens", [])
	var novos: Array = []
	var mantidos: int = 0
	if existentes is Array:
		for entrada in existentes:
			if (entrada is String or entrada is StringName) and String(entrada) == String(id):
				if mantidos < quantidade:
					novos.append(entrada)
					mantidos += 1
			else:
				novos.append(entrada)
	for indice in range(quantidade - mantidos):
		novos.append(String(id))
	inventario["itens"] = novos
	Global.save_data["inventory"] = inventario
	if quantidade > anterior and item.cura_ao_comprar > 0.0:
		InventarioManager.curar_jogador(item.cura_ao_comprar * (quantidade - anterior), false)
	reaplicar_sala(player, id)
	InventarioManager.inventario_alterado.emit()
	return true


static func limpar_itens(player: Node3D) -> bool:
	if not OS.is_debug_build():
		return false
	var valor: Variant = Global.save_data.get("inventory", {})
	var inventario: Dictionary = valor.duplicate(true) if valor is Dictionary else {}
	inventario["itens"] = []
	Global.save_data["inventory"] = inventario
	# Mesmo fora de uma sala, limpa bônus temporários que dependem do inventário.
	Global.save_data["run"]["baralho"] = {}
	reaplicar_sala(player)
	InventarioManager.inventario_alterado.emit()
	return true


static func definir_nivel(categoria: String, nivel: int) -> bool:
	if not OS.is_debug_build() or categoria not in CATEGORIAS:
		return false
	var anterior: int = ProgressionManager.obter_nivel_categoria(categoria)
	nivel = maxi(0, nivel)
	if anterior == nivel:
		return true
	Global.save_data["melhorias"][categoria] = nivel
	ProgressionManager.melhoria_categoria_alterada.emit(categoria, nivel)
	return true


static func zerar_melhorias() -> void:
	for categoria in CATEGORIAS:
		definir_nivel(categoria, 0)


static func sala_atual(player: Node3D) -> Node3D:
	if not is_instance_valid(player):
		return null
	for chave in [VitrolaSala.META, EspelhosSala.META]:
		if player.has_meta(chave):
			var gerente: Node = player.get_meta(chave) as Node
			if is_instance_valid(gerente):
				var sala: Node3D = gerente.get("sala") as Node3D
				if is_instance_valid(sala) and sala.is_inside_tree() and not sala.is_queued_for_deletion():
					return sala
	return null


static func reaplicar_sala(player: Node3D, apenas_item: StringName = &"") -> bool:
	if not OS.is_debug_build():
		return false
	# Remover o Baralho também funciona sem uma sala registrada.
	if apenas_item == &"baralho_cartas" and InventarioManager.obter_quantidade(apenas_item) == 0:
		Global.save_data["run"]["baralho"] = {}
	var sala: Node3D = sala_atual(player)
	if sala == null or player.get("morto") == true:
		return false
	if apenas_item in [&"", &"baralho_cartas"]:
		var id: String = str(sala.get("room_id")) if int(sala.get("room_id")) >= 0 else str(sala.get_path())
		BaralhoCartas.entrar_sala(id, player, null, true)
	if apenas_item in [&"", &"espelho_estranho"]:
		EspelhosSala.entrar_sala(sala, player, true)
	if apenas_item in [&"", &"vitrola"]:
		VitrolaSala.entrar_sala(sala, player, true)
	return true
