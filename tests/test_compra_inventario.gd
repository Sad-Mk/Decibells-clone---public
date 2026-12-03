extends Node
## Executar: godot --headless --path . res://tests/test_compra_inventario.tscn

var _falhas: int = 0
var _verificacoes: int = 0
var _slot: int = 900000 + OS.get_process_id()
var _dados_anteriores: Dictionary
var _slot_anterior: int
var _tempo_anterior: float
var _contando_anterior: bool
var _kills_anteriores: float


func _ready() -> void:
	_executar.call_deferred()


func _verificar(condicao: bool, mensagem: String) -> void:
	_verificacoes += 1
	if not condicao:
		_falhas += 1
		push_error("FALHOU: " + mensagem)


func _executar() -> void:
	if FileAccess.file_exists(SaveManager.get_save_path(_slot)):
		push_error("O slot temporário do teste já existe; nenhum save foi alterado.")
		get_tree().quit(1)
		return
	_dados_anteriores = Global.save_data.duplicate(true)
	_slot_anterior = Global.current_slot
	_tempo_anterior = Global.tempo_jogo
	_contando_anterior = Global.contando_tempo
	_kills_anteriores = Global.inimigos_mortos
	Global.resetar_save_data()
	Global.contando_tempo = false
	Global.current_slot = _slot
	Global.save_data["run"]["seed"] = 9223372036854770000
	Global.save_data["player"]["dinheiro"] = 9999
	Global.save_data["inventory"]["capacidadeMax"] = 1
	var atributos: Dictionary = Global.save_data["player"].duplicate(true)
	var armas: Dictionary = Global.save_data["weapons"].duplicate(true)
	var stats: Dictionary = Global.save_data["stats"].duplicate(true)

	var catalogo: CatalogoItens = InventarioManager.CATALOGO
	_verificar(catalogo.itens.size() == 8, "Catálogo mantém os oito itens.")
	_verificar(catalogo.obter_ids().size() == catalogo.itens.size(), "IDs únicos e preenchidos.")
	for item in catalogo.itens:
		_verificar(item.obter_icone() != null, "Ícone disponível: " + item.nome)
		if item.obter_icone() != null:
			_verificar(item.obter_icone().get_image().get_used_rect().has_area(), "Ícone tem pixels visíveis: " + item.nome)
		# Artes externas podem usar "default"; o ícone acima verifica a resolução real.
		_verificar(item.sprite_frames != null and not item.sprite_frames.get_animation_names().is_empty(), "Animação disponível: " + item.nome)

	var estoque: Dictionary = InventarioManager.obter_estoque_loja()
	var chave: String = InventarioManager.obter_chave_loja()
	_verificar(estoque["ids"].size() == 4, "Quatro ofertas por andar.")
	_verificar(estoque["ids"] == InventarioManager.obter_estoque_loja()["ids"], "Estoque estável ao consultar novamente.")
	var item: ItemLoja = catalogo.obter_item(StringName(estoque["ids"][0]))
	var jogo: Node2D = Node2D.new()
	get_tree().root.add_child(jogo)
	get_tree().current_scene = jogo
	var tela: CanvasLayer = load("res://Assets/Scenes/Loja/TelaLoja.tscn").instantiate()
	jogo.add_child(tela)
	_verificar(tela.abrir(), "Loja abre na cena real.")
	var botao: Button = tela.get_node("Control/Margem/Layout/ItemSlot1/InspecionarItem")
	Global.save_data["run"]["dinheiro"] = item.preco - 1
	botao.pressed.emit()
	_verificar(InventarioManager.obter_itens().is_empty(), "Saldo insuficiente não entrega item.")
	_verificar(ProgressionManager.obter_dinheiro() == item.preco - 1, "Saldo insuficiente não debita moedas.")
	_verificar(InventarioManager.obter_estoque_loja()["comprados"].is_empty(), "Saldo insuficiente não vende a oferta.")
	_verificar(tela.descricao_label.text.contains("Moedas insuficientes"), "Loja explica a falta de moedas.")

	Global.save_data["run"]["dinheiro"] = item.preco
	botao.pressed.emit()
	_verificar(ProgressionManager.obter_dinheiro() == 0, "Saldo exato compra com o dinheiro da HUD.")
	_verificar(InventarioManager.obter_itens() == [String(item.id_item)], "Compra entrega o ID correto.")
	_verificar(botao.disabled, "Oferta vendida fica indisponível.")
	_verificar(tela.get_node("Control/Margem/Layout/ItemSlot1/Vendido").visible, "Oferta recebe marca de vendido.")
	_verificar(tela.moedas_label.text == "Moedas: 0", "Saldo da loja atualiza após compra.")
	botao.pressed.emit()
	_verificar(InventarioManager.obter_itens().size() == 1, "Clique repetido não entrega outro item.")
	_verificar(ProgressionManager.obter_dinheiro() == 0, "Clique repetido não cobra novamente.")
	_verificar(Global.save_data["player"] == atributos, "Compra preserva atributos do player e efeitos ativos.")
	_verificar(Global.save_data["weapons"] == armas and Global.save_data["stats"] == stats, "Compra não aplica efeitos nas armas ou stats.")
	tela.fechar()
	await get_tree().process_frame
	tela = load("res://Assets/Scenes/Loja/TelaLoja.tscn").instantiate()
	jogo.add_child(tela)
	_verificar(tela.abrir(), "Loja reabre.")
	_verificar(tela.get_node("Control/Margem/Layout/ItemSlot1/InspecionarItem").disabled, "Oferta continua vendida após reabrir.")
	tela.fechar()
	await get_tree().process_frame

	Global.resetar_save_data()
	_verificar(SaveManager.carregar(_slot), "Compra salva automaticamente no slot atual.")
	_verificar(InventarioManager.obter_itens() == [String(item.id_item)], "Inventário sobrevive ao save/load.")
	_verificar(ProgressionManager.obter_dinheiro() == 0, "Saldo sobrevive ao save/load.")
	_verificar(InventarioManager.obter_chave_loja() == chave, "Seed de 64 bits mantém a identidade da loja.")
	_verificar(InventarioManager.obter_estoque_loja()["ids"] == estoque["ids"], "Save/load mantém as mesmas ofertas.")
	_verificar(InventarioManager.comprar_item(chave, item.id_item) == InventarioManager.ResultadoCompra.JA_VENDIDO, "Save/load não repõe oferta vendida.")
	_verificar(InventarioManager.comprar_item(chave, &"item_inexistente") == InventarioManager.ResultadoCompra.OFERTA_INVALIDA, "ID desconhecido não pode ser comprado.")
	var fora_da_loja: String = ""
	for id in catalogo.obter_ids():
		if not estoque["ids"].has(id):
			fora_da_loja = id
			break
	_verificar(InventarioManager.comprar_item(chave, StringName(fora_da_loja)) == InventarioManager.ResultadoCompra.OFERTA_INVALIDA, "Itens fora das quatro ofertas não podem ser comprados.")

	# Sem slot ativo, o jogo isolado continua permitindo compras em memória.
	Global.current_slot = -1
	Global.save_data["run"]["dinheiro"] = 100
	Global.save_data["run"]["andar"]["numero"] = 2
	var segundo_estoque: Dictionary = InventarioManager.obter_estoque_loja()
	_verificar(segundo_estoque["comprados"].is_empty(), "Novo andar começa com ofertas disponíveis.")
	_verificar(InventarioManager.obter_itens().size() == 1, "Mudar de andar mantém o inventário.")
	_verificar(InventarioManager.comprar_item(chave, item.id_item) == InventarioManager.ResultadoCompra.OFERTA_INVALIDA, "Tela antiga não compra ofertas de outro andar.")
	var segundo_item: ItemLoja = catalogo.obter_item(StringName(segundo_estoque["ids"][0]))
	var preco_anterior: int = segundo_item.preco
	segundo_item.preco = 0
	_verificar(InventarioManager.comprar_item(InventarioManager.obter_chave_loja(), segundo_item.id_item) == InventarioManager.ResultadoCompra.SUCESSO, "Preço zero também entrega um item.")
	segundo_item.preco = preco_anterior
	_verificar(InventarioManager.obter_itens().size() == 2, "Capacidade antiga do save não limita o inventário.")
	_verificar(ProgressionManager.obter_dinheiro() == 100, "Item gratuito não altera o saldo.")

	# A mesma oferta pode voltar em outro andar, gerando uma segunda cópia.
	for andar in range(3, 100):
		Global.save_data["run"]["andar"]["numero"] = andar
		if InventarioManager.obter_estoque_loja()["ids"].has(String(item.id_item)):
			_verificar(InventarioManager.comprar_item(InventarioManager.obter_chave_loja(), item.id_item) == InventarioManager.ResultadoCompra.SUCESSO, "Outro andar aceita uma segunda cópia do mesmo item.")
			break
	_verificar(InventarioManager.obter_itens().count(String(item.id_item)) == 2, "Inventário preserva cópias repetidas.")

	await _verificar_inventario_visual(jogo, item)
	_verificar_save_antigo()
	_verificar_erro_gravacao()
	Global.resetar_save_data()
	_verificar(InventarioManager.obter_itens().is_empty(), "Nova partida limpa o inventário.")
	_verificar(Global.save_data["run"]["lojas"].is_empty(), "Nova partida limpa as ofertas vendidas.")

	jogo.queue_free()
	await get_tree().process_frame
	DirAccess.remove_absolute(SaveManager.get_save_path(_slot))
	Global.save_data = _dados_anteriores
	Global.current_slot = _slot_anterior
	Global.tempo_jogo = _tempo_anterior
	Global.contando_tempo = _contando_anterior
	Global.inimigos_mortos = _kills_anteriores
	print("Compra e inventário: %d verificações, %d falhas." % [_verificacoes, _falhas])
	get_tree().quit(0 if _falhas == 0 else 1)


func _verificar_inventario_visual(jogo: Node, item: ItemLoja) -> void:
	var config: Control = Control.new()
	config.name = "ConfiguracoesMenu"
	config.hide()
	jogo.add_child(config)
	var menu: CanvasLayer = CanvasLayer.new()
	jogo.add_child(menu)
	var painel: PanelContainer = load("res://Assets/Scenes/UI/hud/InventarioPausa.tscn").instantiate()
	painel.configuracoes_path = NodePath("../../ConfiguracoesMenu")
	menu.add_child(painel)
	var grade: GridContainer = painel.get_node("Margem/Coluna/Rolagem/Grade")
	_verificar(grade.get_child_count() == InventarioManager.obter_itens().size(), "Um ícone para cada item comprado.")
	_verificar(grade.get_child(0).icon == item.obter_icone(), "Inventário usa o sprite atual do catálogo.")
	menu.hide()
	Global.save_data["inventory"]["itens"] = []
	menu.show()
	_verificar(grade.get_child_count() == 0 and painel.get_node("Margem/Coluna/Vazio").visible, "Abrir o menu atualiza o inventário após troca de dados.")
	config.show()
	_verificar(not painel.visible, "Inventário dá lugar às configurações.")
	config.hide()
	_verificar(painel.visible, "Fechar configurações devolve o inventário.")
	var muitos_itens: Array[String] = []
	for indice in range(1000):
		muitos_itens.append(String(item.id_item))
	Global.save_data["inventory"]["itens"] = muitos_itens
	menu.hide()
	menu.show()
	await get_tree().process_frame
	await get_tree().process_frame
	_verificar(grade.get_child_count() == 1000, "Inventário mostra 1.000 itens sem cortar a lista.")
	var rolagem: ScrollContainer = painel.get_node("Margem/Coluna/Rolagem")
	_verificar(rolagem.get_v_scroll_bar().visible, "Itens excedentes ficam acessíveis por rolagem.")
	Global.save_data["inventory"]["itens"] = ["id_de_item_removido"]
	menu.hide()
	menu.show()
	_verificar(grade.get_child_count() == 1 and grade.get_child(0).text == "?", "ID indisponível mantém a entrada no inventário.")


func _verificar_save_antigo() -> void:
	var antigo: Dictionary = Global.save_data_padrao.duplicate(true)
	antigo.erase("inventory")
	antigo["run"].erase("lojas")
	antigo["run"]["seed"] = "1234567"
	var arquivo: FileAccess = FileAccess.open(SaveManager.get_save_path(_slot), FileAccess.WRITE)
	arquivo.store_string(JSON.stringify(antigo))
	arquivo.close()
	_verificar(SaveManager.carregar(_slot), "Save antigo sem inventário ou lojas continua carregando.")
	_verificar(InventarioManager.obter_itens().is_empty(), "Save antigo recebe inventário vazio.")
	_verificar(InventarioManager.obter_estoque_loja()["ids"].size() == 4, "Save antigo recebe estoque válido.")


func _verificar_erro_gravacao() -> void:
	var slot_erro: int = _slot + 1
	var caminho: String = SaveManager.get_save_path(slot_erro)
	if FileAccess.file_exists(caminho) or DirAccess.dir_exists_absolute(caminho):
		_verificar(false, "Caminho temporário para falha de save deve estar livre.")
		return
	DirAccess.make_dir_absolute(caminho)
	Global.current_slot = slot_erro
	Global.save_data["run"]["dinheiro"] = 100
	var estoque: Dictionary = InventarioManager.obter_estoque_loja()
	var item: ItemLoja = InventarioManager.CATALOGO.obter_item(StringName(estoque["ids"][0]))
	var itens_antes: Array[String] = InventarioManager.obter_itens()
	print("Teste de falha de gravação: o próximo erro de abertura do SaveManager é esperado.")
	_verificar(InventarioManager.comprar_item(InventarioManager.obter_chave_loja(), item.id_item) == InventarioManager.ResultadoCompra.ERRO_AO_SALVAR, "Falha de gravação informa que a compra não foi concluída.")
	_verificar(ProgressionManager.obter_dinheiro() == 100, "Falha de gravação devolve o dinheiro.")
	_verificar(InventarioManager.obter_itens() == itens_antes, "Falha de gravação remove o item da tentativa.")
	_verificar(InventarioManager.obter_estoque_loja()["comprados"].is_empty(), "Falha de gravação mantém a oferta disponível.")
	DirAccess.remove_absolute(caminho)
	Global.current_slot = _slot
