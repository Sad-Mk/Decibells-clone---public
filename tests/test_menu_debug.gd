extends Node
## Executar: godot --headless --path . res://tests/test_menu_debug.tscn

class PausaTeste extends Control:
	var is_paused: bool = false

var _total: int = 0
var _falhas: int = 0
var _slot: int = 1010000 + OS.get_process_id()
var _jogo: Node3D
var _player: CharacterBody3D
var _menu: CanvasLayer
var _sala: Room


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_executar.call_deferred()


func _verificar(condicao: bool, mensagem: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		push_error("FALHOU: " + mensagem)


func _perto(atual: float, esperado: float, mensagem: String) -> void:
	_verificar(is_equal_approx(atual, esperado), "%s (%.5f / %.5f)" % [mensagem, atual, esperado])


func _f2(eco: bool = false) -> void:
	var evento: InputEventKey = InputEventKey.new()
	evento.keycode = KEY_F2
	evento.pressed = true
	evento.echo = eco
	Input.parse_input_event(evento)
	evento = InputEventKey.new()
	evento.keycode = KEY_F2
	Input.parse_input_event(evento)


func _executar() -> void:
	if FileAccess.file_exists(SaveManager.get_save_path(_slot)) or DirAccess.dir_exists_absolute(SaveManager.get_save_path(_slot)):
		push_error("O slot temporário já existe; nenhum save foi alterado.")
		get_tree().quit(1)
		return
	var dados: Dictionary = Global.save_data.duplicate(true)
	var slot: int = Global.current_slot
	var tempo: float = Global.tempo_jogo
	var contando: bool = Global.contando_tempo
	var kills: float = Global.inimigos_mortos
	var mouse: Input.MouseMode = Input.mouse_mode
	Global.resetar_save_data()
	Global.current_slot = -1
	Global.save_data["run"]["seed"] = 123456789
	Global.save_data["run"]["dinheiro"] = 77
	Global.save_data["melhorias"]["pontos_disponiveis"] = 5
	for acao in ["f11", "dodge", "change_weapon", "attack_unico", "interact"]:
		if not InputMap.has_action(acao):
			InputMap.add_action(acao)
	get_tree().root.size = Vector2i(1280, 720)
	get_tree().root.content_scale_size = Vector2i(1280, 720)
	_jogo = Node3D.new()
	get_tree().root.add_child(_jogo)
	get_tree().current_scene = _jogo
	_player = load("res://Assets/Scenes/Player/Sonata-Player3d.tscn").instantiate()
	_jogo.add_child(_player)
	_player.set_process(false)
	_player.set_physics_process(false)
	_player.set_process_input(false)
	Global.contando_tempo = false
	_menu = _player.get_node("MenuDebug")
	await _verificar_menu_e_itens()
	_verificar_melhorias()
	await _verificar_sala()
	await _verificar_pausas()
	_verificar_save()
	_menu.abrir()
	_menu.queue_free()
	await get_tree().process_frame
	_verificar(not get_tree().paused, "Remover o menu aberto restaura a pausa.")
	_jogo.queue_free()
	await get_tree().process_frame
	DirAccess.remove_absolute(SaveManager.get_save_path(_slot))
	Global.save_data = dados
	Global.current_slot = slot
	Global.tempo_jogo = tempo
	Global.contando_tempo = contando
	Global.inimigos_mortos = kills
	Input.mouse_mode = mouse
	print("MenuDebug: %d verificações, %d falhas." % [_total, _falhas])
	get_tree().quit(0 if _falhas == 0 else 1)


func _verificar_menu_e_itens() -> void:
	_verificar(not _menu.visible and not _menu.painel.is_visible_in_tree(), "Menu começa oculto e não força o cursor normal.")
	_verificar(_menu.linhas_itens.size() == 8 and _menu.linhas_melhorias.size() == 3, "Catálogo e três melhorias têm controles próprios.")
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	# Drivers headless podem manter o modo visível: compara o estado aceito pelo driver.
	var modo_mouse: Input.MouseMode = Input.mouse_mode
	_f2()
	await get_tree().process_frame
	await get_tree().process_frame
	_verificar(_menu.aberta and get_tree().paused, "F2 abre o menu e pausa a partida.")
	_verificar(_menu.painel.is_visible_in_tree() and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Menu aberto mostra interface e mouse.")
	_f2(true)
	await get_tree().process_frame
	await get_tree().process_frame
	_verificar(_menu.aberta, "Repetição automática da tecla não fecha o menu.")
	var painel: Control = _menu.get_node("Control/Painel")
	_verificar(Rect2(Vector2.ZERO, Vector2(1280, 720)).encloses(painel.get_global_rect()), "Painel cabe no viewport 1280 × 720.")
	for caminho in ["Cabecalho", "Abas", "Acoes", "Cartas", "Status", "Save"]:
		var controle: Control = _menu.get_node("Control/Painel/Margem/Coluna/" + caminho)
		_verificar(painel.get_global_rect().encloses(controle.get_global_rect()), "Seção visível cabe no painel: " + caminho)
	var linha: HBoxContainer = _menu.linhas_itens[&"manto_adagas"]
	_verificar(linha.size.x <= _menu.lista_itens.get_parent().size.x, "Controles da linha cabem na largura da lista.")
	linha.get_node("Mais1").pressed.emit()
	_verificar(InventarioManager.obter_quantidade(&"manto_adagas") == 1, "Botão + adiciona uma cópia real.")
	_perto(InventarioManager.obter_dano_dash(), 25.0, "Adicionar item habilita o efeito de Dash imediatamente.")
	linha.get_node("Mais10").pressed.emit()
	linha.get_node("Menos1").pressed.emit()
	_verificar(InventarioManager.obter_quantidade(&"manto_adagas") == 10, "Botões +10 e − aplicam as quantidades.")
	linha.get_node("Menos10").pressed.emit()
	linha.get_node("Menos1").pressed.emit()
	_perto(InventarioManager.obter_dano_dash(), 0.0, "Remover todas as cópias desabilita o efeito e não gera quantidade negativa.")
	var spin: SpinBox = _menu.linhas_itens[&"bocal_ouro"].get_node("Quantidade")
	spin.get_line_edit().text = "5000"
	spin.apply()
	_verificar(InventarioManager.obter_quantidade(&"bocal_ouro") == 5000, "Quantidade digitada ultrapassa 1.000 sem teto artificial.")
	_verificar(_menu.lista_itens.get_child_count() == 8, "Quantidade alta mantém uma linha por tipo de item.")
	AjustesDebug.definir_item(_player, &"bocal_ouro", -5)
	_verificar(InventarioManager.obter_quantidade(&"bocal_ouro") == 0 and spin.value == 0, "Remoção externa sincroniza o controle e limita o mínimo a zero.")
	Global.save_data["inventory"]["marcador"] = "preservado"
	Global.save_data["inventory"]["itens"] = ["id_desconhecido", "resina_breu"]
	AjustesDebug.definir_item(_player, &"manto_adagas", 2)
	_verificar(Global.save_data["inventory"]["itens"].has("id_desconhecido") and InventarioManager.obter_quantidade(&"resina_breu") == 1, "Editar um item preserva os demais IDs.")
	_verificar(not AjustesDebug.definir_item(_player, &"inexistente", 2), "ID inválido é recusado.")
	Global.save_data["player"]["vida"] = {"atual": 100.0, "max": 300.0}
	AjustesDebug.definir_item(_player, &"vela_dourada", 3)
	_perto(float(Global.save_data["player"]["vida"]["atual"]), 190.0, "Três Velas curam 30 cada ao adicionar.")
	_perto(InventarioManager.obter_multiplicador_cura(), 1.15, "Cópias aplicam o bônus de cura.")
	AjustesDebug.definir_item(_player, &"vela_dourada", 1)
	_perto(float(Global.save_data["player"]["vida"]["atual"]), 190.0, "Remover Velas não desfaz a cura já recebida.")
	_perto(InventarioManager.obter_multiplicador_cura(), 1.05, "Remover cópias reduz o bônus passivo.")
	_menu.get_node("Control/Painel/Margem/Coluna/Acoes/LimparItens").pressed.emit()
	_verificar(Global.save_data["inventory"]["itens"].is_empty(), "Limpar inventário remove também IDs desconhecidos.")
	_verificar(Global.save_data["inventory"]["marcador"] == "preservado", "Limpar preserva outros campos do inventário.")
	_verificar(ProgressionManager.obter_dinheiro() == 77, "Debug não cobra moedas.")
	_f2()
	await get_tree().process_frame
	await get_tree().process_frame
	_verificar(not _menu.aberta, "F2 fecha o menu.")
	_verificar(not get_tree().paused, "F2 retoma a partida.")
	_verificar(Input.mouse_mode == modo_mouse, "F2 restaura o modo anterior do mouse.")


func _verificar_melhorias() -> void:
	var raio: float = (_player.colisao_trompete.shape as SphereShape3D).radius * _player.colisao_trompete.global_basis.get_scale().x
	var spin: SpinBox = _menu.linhas_melhorias[&"folego"].get_node("Quantidade")
	spin.value = 1001
	_verificar(ProgressionManager.obter_nivel_categoria("folego") == 1001, "Níveis também ultrapassam 1.000.")
	_perto((_player.colisao_trompete.shape as SphereShape3D).radius * _player.colisao_trompete.global_basis.get_scale().x, raio + 30.03, "Sinal de melhoria atualiza o alcance real do Player.")
	_perto(ProgressionManager.obter_bonus_categoria("folego", "dano"), 30030.0, "Nível ajustado altera o bônus real de dano.")
	AjustesDebug.definir_nivel("finesse", 1001)
	_perto(ProgressionManager.obter_recarga_dash(), 0.0, "Nível alto respeita a recarga mínima do jogo.")
	_verificar(not AjustesDebug.definir_nivel("inexistente", 3), "Categoria desconhecida é recusada.")
	_menu.get_node("Control/Painel/Margem/Coluna/Acoes/ZerarMelhorias").pressed.emit()
	for categoria in AjustesDebug.CATEGORIAS:
		_verificar(ProgressionManager.obter_nivel_categoria(categoria) == 0, "Botão zera " + categoria)
	_perto((_player.colisao_trompete.shape as SphereShape3D).radius * _player.colisao_trompete.global_basis.get_scale().x, raio, "Zerar melhorias devolve o alcance original.")
	_verificar(ProgressionManager.obter_pontos_melhoria() == 5, "Ajustes não gastam nem devolvem pontos.")


func _verificar_sala() -> void:
	_verificar(not AjustesDebug.reaplicar_sala(_player), "Reaplicar sem sala retorna sem criar entidades órfãs.")
	_sala = Room.new()
	_sala.room_id = 1
	_sala.combat_room = false
	for nome in ["RoomTrigger", "CombatArea"]:
		var area: Area3D = Area3D.new()
		area.name = nome
		area.collision_layer = 0
		var forma: CollisionShape3D = CollisionShape3D.new()
		var caixa: BoxShape3D = BoxShape3D.new()
		caixa.size = Vector3(18, 4, 18)
		forma.shape = caixa
		area.add_child(forma)
		_sala.add_child(area)
	var piso: StaticBody3D = StaticBody3D.new()
	piso.position.y = -0.1
	var forma: CollisionShape3D = CollisionShape3D.new()
	var caixa: BoxShape3D = BoxShape3D.new()
	caixa.size = Vector3(18, 0.2, 18)
	forma.shape = caixa
	piso.add_child(forma)
	_sala.add_child(piso)
	_jogo.add_child(_sala)
	_player.position = Vector3(7, 0.03, 7)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	_sala._on_room_trigger_body_entered(_player)
	_verificar(AjustesDebug.sala_atual(_player) == _sala, "Debug encontra a sala registrada pelo fluxo real.")
	_menu.abrir()
	AjustesDebug.definir_item(_player, &"espelho_estranho", 7)
	var espelhos: EspelhosSala = _player.get_meta(EspelhosSala.META) as EspelhosSala
	_verificar(espelhos.espelhos.size() == 2, "Adicionar sete cópias cria dois Espelhos na sala atual, mesmo pausada.")
	AjustesDebug.definir_item(_player, &"vitrola", 2)
	var vitrolas: VitrolaSala = _player.get_meta(VitrolaSala.META) as VitrolaSala
	_verificar(is_instance_valid(vitrolas.vitrola), "Adicionar Vitrola cria a entidade imediatamente.")
	if is_instance_valid(vitrolas.vitrola):
		_perto(vitrolas.vitrola.dano_por_segundo, 8.0, "Vitrola usa o dano das duas cópias.")
		vitrolas.vitrola.estado["golpes_restantes"] = 1
	AjustesDebug.definir_item(_player, &"baralho_cartas", 2)
	_verificar(BaralhoCartas.obter_cartas().size() == 2, "Adicionar Baralho sorteia uma carta por cópia na sala atual.")
	var cartas: Array[Dictionary] = BaralhoCartas.obter_cartas()
	AjustesDebug.definir_item(_player, &"resina_breu", 1)
	_verificar(BaralhoCartas.obter_cartas() == cartas, "Alterar outro item não sorteia o Baralho novamente.")
	var id: int = espelhos.espelhos[0].get_instance_id()
	_menu.get_node("Control/Painel/Margem/Coluna/Acoes/Reaplicar").pressed.emit()
	_verificar(espelhos.espelhos[0].get_instance_id() != id, "Reaplicar recria os Espelhos.")
	_verificar(is_instance_valid(vitrolas.vitrola) and vitrolas.vitrola.estado["golpes_restantes"] == 4, "Reaplicar restaura a resistência da Vitrola.")
	_verificar(BaralhoCartas.obter_cartas().size() == 2, "Reaplicar mantém a quantidade de cartas.")
	AjustesDebug.definir_item(_player, &"espelho_estranho", 0)
	AjustesDebug.definir_item(_player, &"vitrola", 0)
	AjustesDebug.definir_item(_player, &"baralho_cartas", 0)
	_verificar(espelhos.espelhos.is_empty() and not is_instance_valid(vitrolas.vitrola), "Remover itens da sala elimina as entidades ativas.")
	_verificar(BaralhoCartas.obter_cartas().is_empty() and BaralhoCartas.obter_bonus_dano() == 0.0 and BaralhoCartas.obter_bonus_dash() == 0.0 and BaralhoCartas.obter_bonus_dinheiro() == 0.0, "Remover Baralho elimina todos os bônus temporários.")
	_menu.fechar()
	await get_tree().process_frame


func _verificar_pausas() -> void:
	get_tree().paused = true
	_menu.abrir()
	_menu.fechar()
	_verificar(get_tree().paused, "Uma pausa externa sem interface é preservada.")
	var pausa: PausaTeste = PausaTeste.new()
	_jogo.add_child(pausa)
	pausa.is_paused = true
	_menu.abrir()
	pausa.is_paused = false
	get_tree().paused = false
	await get_tree().process_frame
	await get_tree().process_frame
	_verificar(get_tree().paused, "Debug mantém a partida pausada se outro menu fechar.")
	_menu.fechar()
	_verificar(not get_tree().paused, "Fechar debug retoma a partida após o outro menu fechar.")
	_menu.abrir()
	pausa.is_paused = true
	_menu.fechar()
	_verificar(get_tree().paused, "Fechar debug mantém o Menu de Pausa aberto.")
	pausa.is_paused = false
	get_tree().paused = false
	pausa.queue_free()
	await get_tree().process_frame
	var loja: Node = Node.new()
	_jogo.add_child(loja)
	loja.add_to_group(&"loja_aberta")
	get_tree().paused = true
	_menu.abrir()
	_menu.fechar()
	_verificar(get_tree().paused, "Fechar debug mantém a pausa da loja.")
	loja.queue_free()
	get_tree().paused = false
	await get_tree().process_frame
	var popup: CanvasLayer = load("res://Assets/Scenes/UI/upgrades/UpgradePopup.tscn").instantiate()
	_jogo.add_child(popup)
	_verificar(get_tree().has_group(&"upgrade_popup"), "Teste usa popup real, registrado mesmo enquanto oculto.")
	_menu.abrir()
	_menu.fechar()
	_verificar(not get_tree().paused, "Popup de melhorias oculto não impede retomar a partida.")
	popup.abrir()
	_menu.abrir()
	_menu.fechar()
	_verificar(get_tree().paused, "Popup de melhorias aberto conserva sua pausa ao fechar debug.")
	popup.fechar()
	_verificar(not get_tree().paused, "Melhorias continuam retomando a partida normalmente.")
	popup.abrir()
	_menu.abrir()
	popup.fechar()
	await get_tree().process_frame
	_menu.fechar()
	_verificar(not get_tree().paused, "Fechar melhorias durante o debug não deixa pausa residual.")
	popup.pausar_jogo_ao_abrir = false
	popup.abrir()
	_menu.abrir()
	_menu.fechar()
	_verificar(not get_tree().paused, "Debug respeita a opção de melhorias sem pausa.")
	popup.fechar()
	popup.queue_free()
	await get_tree().process_frame


func _verificar_save() -> void:
	Global.current_slot = _slot
	_verificar(SaveManager.salvar(_slot), "Cria um save temporário anterior às alterações.")
	var antes: String = FileAccess.get_file_as_string(SaveManager.get_save_path(_slot))
	AjustesDebug.definir_item(_player, &"manto_adagas", 3)
	AjustesDebug.definir_nivel("ritmo", 42)
	_verificar(FileAccess.get_file_as_string(SaveManager.get_save_path(_slot)) == antes, "Editar debug não grava automaticamente no disco.")
	_verificar(SaveManager.salvar(_slot), "Save normal aceita os ajustes de debug.")
	AjustesDebug.limpar_itens(_player)
	AjustesDebug.zerar_melhorias()
	_verificar(SaveManager.carregar(_slot), "Carrega o save com os ajustes.")
	_verificar(InventarioManager.obter_quantidade(&"manto_adagas") == 3 and ProgressionManager.obter_nivel_categoria("ritmo") == 42, "Itens e níveis ajustados persistem no fluxo normal de save.")
	_verificar(ProgressionManager.obter_dinheiro() == 77 and ProgressionManager.obter_pontos_melhoria() == 5, "Save preserva moedas e pontos de melhoria.")
