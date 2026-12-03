extends Node
## Executar: godot --headless --path . res://tests/test_visuais_itens.tscn

class AlvoTeste extends CharacterBody3D:
	var vida: float = 100.0
	var morto: bool = false
	func receive_damage(dano: float, _origem = null, _arma = null) -> void:
		vida -= dano

var _total: int = 0
var _falhas: int = 0
var _jogo: Node3D
var _player: CharacterBody3D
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


func _executar() -> void:
	var dados: Dictionary = Global.save_data.duplicate(true)
	var slot: int = Global.current_slot
	var contando: bool = Global.contando_tempo
	Global.resetar_save_data()
	Global.current_slot = -1
	Global.save_data["run"]["seed"] = 123456789
	_jogo = Node3D.new()
	get_tree().root.add_child(_jogo)
	get_tree().current_scene = _jogo
	_player = load("res://Assets/Scenes/Player/Sonata-Player3d.tscn").instantiate()
	_jogo.add_child(_player)
	_player.set_process(false)
	_player.set_physics_process(false)
	_player.set_process_input(false)
	Global.contando_tempo = false
	await _verificar_cartas()
	await _verificar_vitrola()
	_jogo.queue_free()
	await get_tree().process_frame
	Global.save_data = dados
	Global.current_slot = slot
	Global.contando_tempo = contando
	print("Visuais dos itens: %d verificações, %d falhas." % [_total, _falhas])
	get_tree().quit(0 if _falhas == 0 else 1)


func _verificar_cartas() -> void:
	var hud: CanvasLayer = load("res://Assets/Scenes/UI/information/player-ig-info/Vida-Folego/lifeAndBreath.tscn").instantiate()
	_jogo.add_child(hud)
	var cartas_hud: HBoxContainer = hud.get_node("CartasHUD")
	_verificar(not cartas_hud.visible, "HUD fica vazia quando nenhuma carta está ativa.")
	var cartas: Array[Dictionary] = []
	for naipe in range(4):
		for valor in [0, 10]:
			cartas.append(BaralhoCartas.criar_carta(naipe * 13 + valor))
	Global.save_data["run"]["baralho"] = {"chave_sala": "123456789:1:teste", "cartas": cartas}
	InventarioManager.baralho_ativado.emit(cartas)
	_verificar(cartas_hud.visible and cartas_hud.get_child_count() == 8, "Cada naipe aparece em suas versões normal e figura.")
	for indice in range(8):
		var celula: PanelContainer = cartas_hud.get_child(indice)
		_verificar(celula.get_node("Placeholder").visible and not celula.get_node("Arte").visible, "Sem sprite, a carta continua visível: %d." % indice)
		_verificar(celula.get_node("Placeholder/Tipo").text == ("N" if indice % 2 == 0 else "F"), "Normal e figura têm identificação distinta.")
		var textura: GradientTexture2D = GradientTexture2D.new()
		textura.width = 16
		textura.height = 24
		cartas_hud.set(BaralhoCartas.NAIPES[indice / 2] + ("_normal" if indice % 2 == 0 else "_figura"), textura)
	cartas_hud.atualizar()
	for indice in range(8):
		var celula: PanelContainer = cartas_hud.get_child(indice)
		var chave: String = BaralhoCartas.NAIPES[indice / 2] + ("_normal" if indice % 2 == 0 else "_figura")
		_verificar(celula.get_node("Arte").texture == cartas_hud.get(chave) and not celula.get_node("Placeholder").visible, "Campo do Inspetor seleciona a textura correta: " + chave)
	var antes: Array[Dictionary] = BaralhoCartas.obter_cartas()
	cartas_hud.atualizar()
	_verificar(BaralhoCartas.obter_cartas() == antes, "Exibir ou atualizar a HUD não sorteia nem modifica cartas.")
	for indice in range(1000):
		cartas.append(BaralhoCartas.criar_carta(0))
	Global.save_data["run"]["baralho"]["cartas"] = cartas
	InventarioManager.baralho_ativado.emit(cartas)
	_verificar(cartas_hud.get_child_count() == 8, "Mil cópias repetidas não fazem a HUD crescer sem limite.")
	_verificar(cartas_hud.get_child(0).get_node("Quantidade").text == "×1001", "Contador mostra todas as cartas iguais.")
	_verificar(cartas_hud.get_child(0).tooltip_text.contains("300,3"), "Tooltip soma o efeito das cartas agrupadas.")
	await get_tree().process_frame
	await get_tree().process_frame
	var quadro: Sprite2D = hud.get_node("Sprite2D")
	var fundo: Rect2 = quadro.get_global_transform_with_canvas() * quadro.get_rect()
	var posicao: Vector2 = cartas_hud.get_global_transform_with_canvas().origin
	_verificar(posicao.y >= fundo.end.y and posicao.y - fundo.end.y <= 20.0, "Cartas ficam logo abaixo da moldura de HP e fôlego.")
	_verificar(cartas_hud.size.x <= fundo.size.x + 1.0, "Oito variantes cabem na largura da HUD.")
	var contador: Label = cartas_hud.get_child(0).get_node("Quantidade")
	contador.text = "×999999999999"
	_verificar(contador.get_combined_minimum_size().x <= 44.0, "Contadores muito grandes não esticam os ícones.")
	Global.save_data["run"]["baralho"] = JSON.parse_string(JSON.stringify(Global.save_data["run"]["baralho"]))
	var restaurada: HBoxContainer = load("res://Assets/Scenes/UI/hud/CartasHUD.tscn").instantiate()
	hud.add_child(restaurada)
	_verificar(restaurada.get_child_count() == 8, "HUD criada depois de carregar o save restaura as variantes.")
	restaurada.queue_free()
	Global.save_data["run"]["andar"]["numero"] = 2
	cartas_hud._process(0.2)
	_verificar(not cartas_hud.visible, "Cartas de outro andar não permanecem na HUD.")
	Global.save_data["run"]["andar"]["numero"] = 1
	cartas_hud._process(0.2)
	_verificar(cartas_hud.visible, "Restaurar o estado válido atualiza a HUD sem nova ativação.")
	Global.save_data["run"]["baralho"] = {}
	InventarioManager.inventario_alterado.emit()
	_verificar(not cartas_hud.visible and cartas_hud.get_child_count() == 0, "Remover Baralho no debug limpa os ícones imediatamente.")
	hud.queue_free()
	await get_tree().process_frame


func _verificar_vitrola() -> void:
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
	Global.save_data["inventory"]["itens"] = ["vitrola"]
	_jogo.add_child(_sala)
	_player.position = Vector3(7, 0.03, 7)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	_sala._on_room_trigger_body_entered(_player)
	var gerente: VitrolaSala = _player.get_meta(VitrolaSala.META) as VitrolaSala
	var vitrola: VitrolaObjeto = gerente.vitrola as VitrolaObjeto
	_verificar(is_instance_valid(vitrola), "Vitrola nasce com os novos efeitos na sala real.")
	if not is_instance_valid(vitrola):
		return
	vitrola.set_physics_process(false)
	var efeitos: EfeitosVitrola = vitrola.efeitos
	efeitos.set_process(false)
	_verificar(efeitos.atracao.visible and not efeitos.dano.visible, "Atração começa visível e onda de dano aguarda o primeiro tick.")
	_perto(float(efeitos._material_atracao.get_shader_parameter("raio")), vitrola.raio_atracao, "Contorno externo representa o raio real de atração.")
	_verificar(int(efeitos._material_atracao.get_shader_parameter("quantidade_limites")) == 5, "Material recebe o polígono da sala para recorte.")
	var alvo: AlvoTeste = AlvoTeste.new()
	alvo.add_to_group("inimigos")
	_sala.add_child(alvo)
	alvo.global_position = vitrola.global_position + Vector3.RIGHT * 0.5
	vitrola._physics_process(0.5)
	_perto(alvo.vida, 100.0, "Não há tick de dano antes de um segundo.")
	_verificar(not efeitos.dano.visible, "Onda visual não antecipa o dano.")
	vitrola._physics_process(0.5)
	_perto(alvo.vida, 94.0, "Um segundo aplica seis de dano.")
	_verificar(efeitos.dano.visible, "O mesmo tick inicia a onda visual.")
	efeitos._process(efeitos.duracao_pulso * 0.5)
	_perto(float(efeitos._material_dano.get_shader_parameter("raio")), vitrola.raio_dano * 0.5, "Onda expande proporcionalmente ao raio real de dano.")
	get_tree().paused = true
	var tempo: float = efeitos._tempo_pulso
	efeitos.set_process(true)
	await get_tree().create_timer(0.1, true).timeout
	_perto(efeitos._tempo_pulso, tempo, "Pausa congela a onda visual junto com a partida.")
	efeitos.set_process(false)
	get_tree().paused = false
	efeitos._process(efeitos.duracao_pulso)
	_verificar(not efeitos.dano.visible and efeitos.atracao.visible, "Após o pulso, só o limite de atração permanece.")
	vitrola._physics_process(1.0)
	_perto(alvo.vida, 88.0, "O segundo pulso mantém seis de dano por segundo.")
	_verificar(efeitos.dano.visible, "A onda reinicia no segundo tick.")
	Global.save_data["melhorias"]["ritmo"] = 3
	ProgressionManager.melhoria_categoria_alterada.emit("ritmo", 3)
	_perto(float(efeitos._material_atracao.get_shader_parameter("raio")), vitrola.raio_atracao, "Aumentar Ritmo atualiza também o contorno visual.")
	var referencia: WeakRef = weakref(efeitos)
	for i in range(3):
		vitrola.receber_golpe(alvo)
	await get_tree().process_frame
	_verificar(referencia.get_ref() == null, "Quebrar a Vitrola remove os efeitos junto com a entidade.")
