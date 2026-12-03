extends Node
## Executar: godot --headless --path . res://tests/test_slots_loja.tscn

const CENA: PackedScene = preload("res://Assets/Scenes/Loja/TelaLoja.tscn")
var _total: int = 0
var _falhas: int = 0
var _slot: int = 1020000 + OS.get_process_id()
var _jogo: Node2D


func _ready() -> void:
	_executar.call_deferred()


func _verificar(condicao: bool, mensagem: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		push_error("FALHOU: " + mensagem)


func _unicos(ids: Array) -> bool:
	for id in ids:
		if ids.count(id) != 1:
			return false
	return true


func _executar() -> void:
	if FileAccess.file_exists(SaveManager.get_save_path(_slot)) or DirAccess.dir_exists_absolute(SaveManager.get_save_path(_slot)):
		push_error("Slot temporário já existe; nenhum save foi alterado.")
		get_tree().quit(1)
		return
	var dados: Dictionary = Global.save_data.duplicate(true)
	var slot: int = Global.current_slot
	var tempo: float = Global.tempo_jogo
	var contando: bool = Global.contando_tempo
	var kills: float = Global.inimigos_mortos
	Global.resetar_save_data()
	Global.current_slot = -1
	Global.contando_tempo = false
	Global.save_data["run"]["seed"] = 123456789
	_jogo = Node2D.new()
	get_tree().root.add_child(_jogo)
	get_tree().current_scene = _jogo
	var estoque: Dictionary = InventarioManager.obter_estoque_loja()
	_verificar(estoque["ids"].size() == 4 and _unicos(estoque["ids"]), "Estoque novo tem quatro ofertas distintas.")
	Global.save_data["run"]["lojas"].erase(InventarioManager.obter_chave_loja())
	_verificar(InventarioManager.obter_estoque_loja()["ids"] == estoque["ids"], "Mesma seed e andar reproduzem as quatro ofertas.")
	await _verificar_quarto_slot()
	await _verificar_slots_da_cena()
	_jogo.queue_free()
	await get_tree().process_frame
	DirAccess.remove_absolute(SaveManager.get_save_path(_slot))
	Global.save_data = dados
	Global.current_slot = slot
	Global.tempo_jogo = tempo
	Global.contando_tempo = contando
	Global.inimigos_mortos = kills
	print("Slots da loja: %d verificações, %d falhas." % [_total, _falhas])
	get_tree().quit(0 if _falhas == 0 else 1)


func _verificar_quarto_slot() -> void:
	var chave: String = InventarioManager.obter_chave_loja()
	var anteriores: Array = ["baralho_cartas", "espelho_estranho", "vitrola"]
	Global.save_data["run"]["lojas"][chave] = {"ids": anteriores.duplicate(), "comprados": ["espelho_estranho"]}
	Global.save_data["inventory"]["itens"] = ["espelho_estranho"]
	Global.save_data["run"]["dinheiro"] = 100
	Global.current_slot = _slot
	_verificar(SaveManager.salvar(_slot), "Salva estoque antigo de três ofertas.")
	Global.resetar_save_data()
	_verificar(SaveManager.carregar(_slot), "Carrega save antigo sem exigir nova partida.")
	_verificar(InventarioManager.obter_estoque_loja()["ids"] == anteriores, "Consulta comum preserva o estoque salvo.")
	var tela: CanvasLayer = CENA.instantiate()
	_jogo.add_child(tela)
	_verificar(tela.abrir(), "Cena atual da loja abre.")
	var estoque: Dictionary = InventarioManager.obter_estoque_loja()
	_verificar(estoque["ids"].size() == 4 and _unicos(estoque["ids"]), "Abrir a cena completa a quarta oferta sem duplicações.")
	_verificar(estoque["ids"].slice(0, 3) == anteriores and estoque["comprados"] == ["espelho_estranho"], "Migração conserva ofertas, ordem e compras anteriores.")
	_verificar(tela._slots.size() == 4 and tela.obter_itens_expostos().size() == 4, "Os quatro slots estão ligados ao estoque.")
	var quarto: AnimatedSprite2D = tela.get_node("Control/Margem/Layout/ItemSlot4")
	var botao: Button = quarto.get_node("InspecionarItem")
	var item: ItemLoja = tela.obter_itens_expostos()[3]
	_verificar(String(item.id_item) == estoque["ids"][3] and quarto.visible and quarto.is_playing(), "Quarto slot mostra e anima a oferta correta.")
	var terceiro: Button = tela.get_node("Control/Margem/Layout/ItemSlot3/InspecionarItem")
	_verificar(terceiro.get_node(terceiro.focus_neighbor_right) == botao, "Navegação do terceiro slot alcança o quarto.")
	_verificar(botao.get_node(botao.focus_neighbor_right) == tela.get_node("Control/Margem/Layout/ItemSlot1/InspecionarItem"), "Navegação do quarto slot retorna ao primeiro.")
	var escala: Vector2 = quarto.scale
	botao.mouse_entered.emit()
	tela._process(0.2)
	_verificar(tela.descricao_label.text.contains(item.nome) and tela.descricao_label.text.contains(str(item.preco)), "Inspeção do quarto item mostra nome e preço.")
	_verificar(quarto.scale.length() > escala.length(), "Quarto item recebe destaque.")
	if item.preco > 0:
		Global.save_data["run"]["dinheiro"] = item.preco - 1
		botao.pressed.emit()
		_verificar(InventarioManager.obter_itens() == ["espelho_estranho"] and not botao.disabled, "Saldo insuficiente não entrega o quarto item.")
		_verificar(tela.descricao_label.text.contains("Moedas insuficientes"), "Quarto slot informa saldo insuficiente.")
	Global.save_data["run"]["dinheiro"] = 100
	botao.pressed.emit()
	_verificar(InventarioManager.obter_itens() == ["espelho_estranho", String(item.id_item)], "Compra do quarto item entrega a cópia correta.")
	_verificar(ProgressionManager.obter_dinheiro() == 100 - item.preco, "Quarto item desconta o preço correto.")
	_verificar(botao.disabled and quarto.get_node("Vendido").visible, "Quarto slot recebe marca de vendido.")
	botao.pressed.emit()
	_verificar(InventarioManager.obter_itens().size() == 2 and ProgressionManager.obter_dinheiro() == 100 - item.preco, "Cliques repetidos não duplicam a compra.")
	tela.fechar()
	await get_tree().process_frame
	Global.resetar_save_data()
	_verificar(SaveManager.carregar(_slot), "Quarta compra grava pelo SaveManager normal.")
	_verificar(InventarioManager.obter_estoque_loja()["ids"] == estoque["ids"], "Save/load conserva as quatro ofertas migradas.")
	var reaberta: CanvasLayer = CENA.instantiate()
	_jogo.add_child(reaberta)
	_verificar(reaberta.abrir(), "Loja reabre depois do save/load.")
	_verificar(reaberta.get_node("Control/Margem/Layout/ItemSlot4/InspecionarItem").disabled and reaberta.get_node("Control/Margem/Layout/ItemSlot2/InspecionarItem").disabled, "Reabrir mantém vendidas a quarta oferta e a compra antiga.")
	reaberta.fechar()
	await get_tree().process_frame
	Global.current_slot = -1


func _verificar_slots_da_cena() -> void:
	Global.save_data["run"]["andar"]["numero"] += 1
	var tela: CanvasLayer = CENA.instantiate()
	var extra: AnimatedSprite2D = AnimatedSprite2D.new()
	extra.name = "ItemSlot10"
	extra.position = Vector2(1000, 499)
	tela.get_node("Control/Margem/Layout").add_child(extra)
	var decoracao: AnimatedSprite2D = AnimatedSprite2D.new()
	decoracao.name = "Decoracao"
	tela.get_node("Control/Margem/Layout").add_child(decoracao)
	_jogo.add_child(tela)
	_verificar(tela._slots.size() == 5 and tela._slots[4]["sprite"] == extra, "Descobre slots adicionais por ordem numérica e ignora decoração.")
	var estoque: Dictionary = InventarioManager.obter_estoque_loja()
	_verificar(estoque["ids"].size() == 5 and _unicos(estoque["ids"]), "Quantidade de ofertas acompanha a cena.")
	_verificar(extra.has_node("InspecionarItem"), "Slot adicional recebe interação automaticamente.")
	tela.queue_free()
	await get_tree().process_frame
	var menor: CanvasLayer = CENA.instantiate()
	_jogo.add_child(menor)
	_verificar(menor.obter_itens_expostos().size() == 4 and InventarioManager.obter_estoque_loja()["ids"] == estoque["ids"], "Cena menor não apaga ofertas salvas e expõe apenas seus quatro slots.")
	menor.queue_free()
	await get_tree().process_frame
	var catalogo: CatalogoItens = InventarioManager.CATALOGO
	var anteriores: Array[ItemLoja] = catalogo.itens
	var poucos: Array[ItemLoja] = [anteriores[0], anteriores[1]]
	catalogo.itens = poucos
	Global.save_data["run"]["andar"]["numero"] += 1
	var limitada: CanvasLayer = CENA.instantiate()
	_jogo.add_child(limitada)
	_verificar(limitada._slots.size() == 2 and not limitada.get_node("Control/Margem/Layout/ItemSlot3").visible and not limitada.get_node("Control/Margem/Layout/ItemSlot4").visible, "Catálogo menor oculta slots sem oferta.")
	limitada.queue_free()
	await get_tree().process_frame
	catalogo.itens = anteriores
