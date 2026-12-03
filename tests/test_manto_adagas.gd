extends Node
## Executar: godot --headless --path . res://tests/test_manto_adagas.tscn

class AlvoTeste extends CharacterBody3D:
	var dano_recebido: float = 0.0
	var acertos: int = 0
	var atacante: Node
	var dados_ataque: Dictionary = {}
	func receive_damage(dano: float, origem: Node, dados: Dictionary) -> void:
		dano_recebido += dano
		acertos += 1
		atacante = origem
		dados_ataque = dados

var _total: int = 0
var _falhas: int = 0
var _slot: int = 930000 + OS.get_process_id()
var _jogo: Node3D
var _player: CharacterBody3D
var _inicios_ataque: int = 0


func _ready() -> void:
	_executar.call_deferred()


func _verificar(condicao: bool, mensagem: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		push_error("FALHOU: " + mensagem)


func _perto(atual: float, esperado: float, mensagem: String) -> void:
	_verificar(is_equal_approx(atual, esperado), "%s (atual: %.6f, esperado: %.6f)" % [mensagem, atual, esperado])


func _copias(quantidade: int) -> void:
	var ids: Array[String] = []
	for indice in range(quantidade):
		ids.append("manto_adagas")
	Global.save_data["inventory"]["itens"] = ids


func _criar_alvo(posicao: Vector3, bloqueia: bool = true, inimigo: bool = true, raio: float = 0.2) -> AlvoTeste:
	var alvo: AlvoTeste = AlvoTeste.new()
	alvo.collision_layer = 1 if bloqueia else 0
	alvo.collision_mask = 1
	if inimigo:
		alvo.add_to_group("inimigos")
	var corpo: CollisionShape3D = CollisionShape3D.new()
	var caixa: BoxShape3D = BoxShape3D.new()
	caixa.size = Vector3(0.2, 0.7, 0.2)
	corpo.shape = caixa
	alvo.add_child(corpo)
	var hurtbox: Area3D = Area3D.new()
	hurtbox.add_to_group("hurtbox")
	hurtbox.set_meta("owner", alvo)
	hurtbox.collision_layer = 2
	hurtbox.collision_mask = 0
	var colisao: CollisionShape3D = CollisionShape3D.new()
	var esfera: SphereShape3D = SphereShape3D.new()
	esfera.radius = raio
	colisao.shape = esfera
	hurtbox.add_child(colisao)
	alvo.add_child(hurtbox)
	_jogo.add_child(alvo)
	alvo.global_position = posicao
	return alvo


func _sincronizar() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame


func _passos(quantidade: int) -> void:
	for indice in range(quantidade):
		await get_tree().physics_frame
		_player._physics_process(1.0 / Engine.physics_ticks_per_second)


func _dash(direcao: Vector3) -> void:
	_player.esquivando = false
	_player.pode_esquivar = true
	_player.ultima_direcao = direcao
	_player.esquivar()


func _terminar_dash() -> void:
	await get_tree().create_timer(0.3, true).timeout


func _executar() -> void:
	if FileAccess.file_exists(SaveManager.get_save_path(_slot)) or DirAccess.dir_exists_absolute(SaveManager.get_save_path(_slot)):
		push_error("O slot temporário já existe; nenhum save foi alterado.")
		get_tree().quit(1)
		return
	var dados_anteriores: Dictionary = Global.save_data.duplicate(true)
	var slot_anterior: int = Global.current_slot
	var tempo_anterior: float = Global.tempo_jogo
	var contando_anterior: bool = Global.contando_tempo
	var kills_anteriores: float = Global.inimigos_mortos
	var frequencia: int = Engine.physics_ticks_per_second
	Global.resetar_save_data()
	Global.current_slot = -1
	Global.contando_tempo = false
	for acao in ["run", "move_left", "move_right", "move_top", "move_down", "dodge", "change_weapon", "attack_unico"]:
		if not InputMap.has_action(acao):
			InputMap.add_action(acao)
	_jogo = Node3D.new()
	get_tree().root.add_child(_jogo)
	get_tree().current_scene = _jogo
	_player = load("res://Assets/Scenes/Player/Sonata-Player3d.tscn").instantiate()
	_jogo.add_child(_player)
	_player.set_process(false)
	_player.set_physics_process(false)
	Global.contando_tempo = false
	_player.ataque_iniciado.connect(_contar_ataque)
	_copias(0)
	_perto(InventarioManager.obter_dano_dash(), 0.0, "Sem Manto, Dash não tem dano de item.")
	_copias(1)
	_perto(InventarioManager.obter_dano_dash(), 25.0, "Primeira cópia concede 25 de dano.")
	_copias(2)
	_perto(InventarioManager.obter_dano_dash(), 30.0, "Segunda cópia soma cinco de dano.")
	_copias(5)
	_perto(InventarioManager.obter_dano_dash(), 45.0, "Cinco cópias concedem 45 de dano.")
	_copias(1)
	Global.save_data["melhorias"]["folego"] = 10
	Global.save_data["melhorias"]["ritmo"] = 10
	Global.save_data["melhorias"]["finesse"] = 10
	_perto(InventarioManager.obter_dano_dash(), 25.0, "Bônus das armas não multiplicam o dano fixo do Manto.")
	await _verificar_contato_bloqueado()
	await _verificar_varredura_e_filtros()
	await _verificar_parede()
	await _verificar_compra_e_save()
	_verificar_descricao()
	Global.resetar_save_data()
	_perto(InventarioManager.obter_dano_dash(), 0.0, "Nova partida remove o dano do Manto.")
	_player.ataque_iniciado.disconnect(_contar_ataque)
	_jogo.queue_free()
	await get_tree().process_frame
	DirAccess.remove_absolute(SaveManager.get_save_path(_slot))
	Global.save_data = dados_anteriores
	Global.current_slot = slot_anterior
	Global.tempo_jogo = tempo_anterior
	Global.contando_tempo = contando_anterior
	Global.inimigos_mortos = kills_anteriores
	Engine.physics_ticks_per_second = frequencia
	print("Manto de Adagas: %d verificações, %d falhas." % [_total, _falhas])
	get_tree().quit(0 if _falhas == 0 else 1)


func _verificar_contato_bloqueado() -> void:
	_player.global_position = Vector3.ZERO
	var alvo: AlvoTeste = _criar_alvo(Vector3(0.85, 0.31, 0))
	_copias(0)
	await _sincronizar()
	_dash(Vector3.RIGHT)
	await _passos(6)
	_perto(alvo.dano_recebido, 0.0, "Colidir sem possuir Manto preserva o comportamento anterior.")
	await _terminar_dash()
	_player.global_position = Vector3.ZERO
	_copias(1)
	await _sincronizar()
	var folego: float = Global.save_data["player"]["municao"]["atual"]
	_dash(Vector3.RIGHT)
	await _passos(8)
	_verificar(alvo.acertos == 1, "Corpo e hurtbox do mesmo inimigo contam como um acerto por Dash.")
	_perto(alvo.dano_recebido, 25.0, "Contato físico real aplica 25 de dano.")
	_verificar(alvo.atacante == _player and alvo.dados_ataque.get("id_item", "") == "manto_adagas", "Dano identifica o Sonata e o item de origem.")
	_perto(Global.save_data["player"]["municao"]["atual"], folego, "Manto não consome Fôlego.")
	_verificar(_inicios_ataque == 0, "Manto não dispara um ataque de arma nem consome notas de ritmo.")
	_player.esquivar()
	await _passos(2)
	_verificar(alvo.acertos == 1, "Tentativa de esquivar durante recarga não permite outro acerto.")
	await _terminar_dash()
	_player.global_position = Vector3.ZERO
	await _sincronizar()
	_dash(Vector3.RIGHT)
	await _passos(6)
	_verificar(alvo.acertos == 2, "Um novo Dash pode acertar novamente o mesmo inimigo.")
	_perto(alvo.dano_recebido, 50.0, "Dois Dashes válidos somam 50 de dano.")
	await _terminar_dash()
	_copias(2)
	Input.action_press("move_right")
	await _passos(3)
	Input.action_release("move_right")
	_verificar(alvo.acertos == 2, "Contato ao andar não ativa o Manto.")
	alvo.queue_free()
	await _sincronizar()


func _verificar_varredura_e_filtros() -> void:
	Engine.physics_ticks_per_second = 10
	_player.global_position = Vector3.ZERO
	_copias(2)
	var primeiro: AlvoTeste = _criar_alvo(Vector3(0.5, 0.3, 0), false, true, 0.015)
	var segundo: AlvoTeste = _criar_alvo(Vector3(1.0, 0.3, 0), false, true, 0.015)
	var prop: AlvoTeste = _criar_alvo(Vector3(0.7, 0.3, 0), false, false, 0.03)
	# Uma área de sala contém o percurso inteiro e não pode bloquear a varredura.
	var area_sala: Area3D = Area3D.new()
	var forma_sala: CollisionShape3D = CollisionShape3D.new()
	var caixa: BoxShape3D = BoxShape3D.new()
	caixa.size = Vector3(10, 10, 10)
	forma_sala.shape = caixa
	area_sala.add_child(forma_sala)
	_jogo.add_child(area_sala)
	var propria: Area3D = _player.get_node("Hurtbox")
	propria.add_to_group("hurtbox")
	propria.set_meta("owner", _player)
	var vida: float = Global.save_data["player"]["vida"]["atual"]
	await _sincronizar()
	_dash(Vector3.RIGHT)
	await _passos(1)
	_verificar(_player.global_position.x > 1.0, "Teste percorre mais de uma unidade em um único passo físico.")
	_verificar(primeiro.acertos == 1 and segundo.acertos == 1, "Varredura alcança duas hurtboxes finas atravessadas no mesmo passo.")
	_perto(primeiro.dano_recebido, 30.0, "Duas cópias causam 30 de dano no primeiro alvo.")
	_perto(segundo.dano_recebido, 30.0, "Duas cópias causam 30 de dano no segundo alvo.")
	_verificar(prop.acertos == 0, "Objeto fora do grupo de inimigos não recebe dano.")
	_perto(Global.save_data["player"]["vida"]["atual"], vida, "A própria hurtbox do player é ignorada.")
	await _terminar_dash()
	_player.esquivando = false
	var origem: Transform3D = _player._colisao_corpo.global_transform
	_player._manto_adagas.aplicar_contatos(_player, _player._colisao_corpo, origem)
	_verificar(segundo.acertos == 1, "Componente não aplica dano fora de um Dash.")
	primeiro.queue_free()
	segundo.queue_free()
	prop.queue_free()
	area_sala.queue_free()
	Engine.physics_ticks_per_second = 60
	await _sincronizar()


func _verificar_parede() -> void:
	_player.global_position = Vector3.ZERO
	_copias(1)
	var parede: StaticBody3D = StaticBody3D.new()
	var colisao: CollisionShape3D = CollisionShape3D.new()
	var caixa: BoxShape3D = BoxShape3D.new()
	caixa.size = Vector3(0.1, 3, 4)
	colisao.shape = caixa
	parede.add_child(colisao)
	_jogo.add_child(parede)
	parede.position = Vector3(0.65, 0, 0)
	var alvo: AlvoTeste = _criar_alvo(Vector3(1.3, 0.3, 0), false)
	await _sincronizar()
	_dash(Vector3.RIGHT)
	await _passos(8)
	_verificar(_player.global_position.x < 0.5, "Parede bloqueia o movimento real do Dash.")
	_verificar(alvo.acertos == 0, "Manto não atinge o inimigo atrás da parede.")
	await _terminar_dash()
	_player.global_position = Vector3.ZERO
	var lateral: AlvoTeste = _criar_alvo(Vector3(0.24, 0.3, 0.9), false, true, 0.03)
	await _sincronizar()
	_dash(Vector3(1, 0, 1).normalized())
	await _passos(8)
	_verificar(lateral.acertos == 1, "Deslizar ao longo da parede ainda permite acertar um alvo no percurso real.")
	_verificar(alvo.acertos == 0, "Deslizar na parede não acerta o alvo do outro lado.")
	await _terminar_dash()
	_player.morto = true
	_player.esquivando = true
	_player._manto_adagas.aplicar_contatos(_player, _player._colisao_corpo, _player._colisao_corpo.global_transform)
	_verificar(alvo.acertos == 0, "Player morto não aplica dano do Manto.")
	_player.morto = false
	_player.esquivando = false
	parede.queue_free()
	alvo.queue_free()
	lateral.queue_free()
	await _sincronizar()


func _nova_oferta(andar_inicial: int) -> String:
	for numero in range(andar_inicial, andar_inicial + 200):
		Global.save_data["run"]["andar"]["numero"] = numero
		if InventarioManager.obter_estoque_loja()["ids"].has("manto_adagas"):
			return InventarioManager.obter_chave_loja()
	_verificar(false, "Uma das lojas deve oferecer Manto.")
	return ""


func _verificar_compra_e_save() -> void:
	_copias(0)
	Global.current_slot = _slot
	Global.save_data["run"]["seed"] = 123456789
	Global.save_data["run"]["dinheiro"] = 1000
	var vida: float = Global.save_data["player"]["vida"]["atual"]
	var chave: String = _nova_oferta(1)
	_verificar(InventarioManager.comprar_item(chave, &"manto_adagas") == InventarioManager.ResultadoCompra.SUCESSO, "Manto pode ser comprado na loja.")
	_perto(InventarioManager.obter_dano_dash(), 25.0, "Compra ativa o dano de 25 imediatamente.")
	_perto(Global.save_data["player"]["vida"]["atual"], vida, "Compra de Manto não concede a cura da Vela.")
	_verificar(InventarioManager.comprar_item(chave, &"manto_adagas") == InventarioManager.ResultadoCompra.JA_VENDIDO, "Oferta repetida não concede cópia extra.")
	chave = _nova_oferta(int(Global.save_data["run"]["andar"]["numero"]) + 1)
	_verificar(InventarioManager.comprar_item(chave, &"manto_adagas") == InventarioManager.ResultadoCompra.SUCESSO, "Outra loja permite obter uma segunda cópia.")
	_perto(InventarioManager.obter_dano_dash(), 30.0, "Segunda compra soma cinco ao dano.")
	Global.resetar_save_data()
	_verificar(SaveManager.carregar(_slot), "Save com Mantos pode ser carregado.")
	_perto(InventarioManager.obter_dano_dash(), 30.0, "Load restaura o bônus pelas cópias no inventário.")
	_verificar(InventarioManager.obter_quantidade(&"manto_adagas") == 2, "Load preserva as duas cópias.")
	var mult_cura: float = InventarioManager.obter_multiplicador_cura()
	Global.save_data["inventory"]["itens"].append("vela_dourada")
	_perto(InventarioManager.obter_dano_dash(), 30.0, "Vela não altera o dano do Manto.")
	_perto(InventarioManager.obter_multiplicador_cura(), mult_cura + 0.05, "Manto e Vela mantêm seus efeitos independentes.")


func _verificar_descricao() -> void:
	var manto: ItemLoja = InventarioManager.CATALOGO.obter_item(&"manto_adagas")
	var texto: String = manto.obter_descricao_efeitos()
	_verificar(texto.contains("25") and texto.contains("5") and texto.contains("uma vez por inimigo"), "Descrição apresenta dano, cópias e limite por Dash.")
	var base: float = manto.dano_dash
	var extra: float = manto.dano_dash_por_copia_extra
	manto.dano_dash = 20.0
	manto.dano_dash_por_copia_extra = 4.0
	_perto(InventarioManager.obter_dano_dash(), 24.0, "Parâmetros editados no catálogo são usados no gameplay.")
	_verificar(manto.obter_descricao_efeitos().contains("20") and manto.obter_descricao_efeitos().contains("4"), "Descrição acompanha os parâmetros editados.")
	manto.dano_dash = base
	manto.dano_dash_por_copia_extra = extra


func _contar_ataque(_instrumento: StringName) -> void:
	_inicios_ataque += 1
