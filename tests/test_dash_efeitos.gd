extends Node3D
## Executar: godot --headless --path . res://tests/test_dash_efeitos.tscn

var _testes := 0
var _falhas := 0
var _player: CharacterBody3D


func _ready() -> void:
	_executar.call_deferred()


func _check(condicao: bool, descricao: String) -> void:
	_testes += 1
	if not condicao:
		_falhas += 1
		push_error(descricao)


func _corpo(corpo: PhysicsBody3D, pos: Vector3, tamanho: Vector3, camadas: int = 1) -> PhysicsBody3D:
	corpo.collision_layer = camadas
	corpo.collision_mask = camadas
	var colisao := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = tamanho
	colisao.shape = caixa
	corpo.add_child(colisao)
	add_child(corpo)
	corpo.position = pos
	return corpo


func _inimigo(pos: Vector3) -> CharacterBody3D:
	var inimigo := _corpo(CharacterBody3D.new(), pos, Vector3(0.38, 0.65, 0.38)) as CharacterBody3D
	inimigo.add_to_group("inimigos")
	return inimigo


func _quadros(total: int) -> void:
	for i in range(total):
		await get_tree().physics_frame


func _dash() -> void:
	_player.pode_esquivar = true
	_player.ultima_direcao = Vector3.RIGHT
	_player.esquivar()


func _rastros() -> Array[Node]:
	return _player.find_children("DashAfterimage*", "Sprite3D", false, false)


func _executar() -> void:
	for acao in ["run", "move_left", "move_right", "move_top", "move_down", "dodge", "change_weapon", "attack_unico"]:
		if not InputMap.has_action(acao):
			InputMap.add_action(acao)
	Global.resetar_save_data()
	_player = load("res://Assets/Scenes/Player/Sonata-Player3d.tscn").instantiate()
	add_child(_player)
	_player.set_process(false)
	Global.contando_tempo = false
	var piso := _corpo(StaticBody3D.new(), Vector3(0, -0.15, 0), Vector3(30, 0.3, 12), 1)
	var inimigo := _inimigo(Vector3(1.1, 0.35, 0))
	var corpo_modelo := _corpo(StaticBody3D.new(), inimigo.position, Vector3(0.4, 0.65, 0.4), 1)
	corpo_modelo.reparent(inimigo)
	var protegido := _inimigo(Vector3(8, 0.35, 0))
	_player.add_collision_exception_with(protegido)
	await _quadros(6)
	var camada: int = _player.collision_layer
	var mascara: int = _player.collision_mask
	var vida: float = Global.save_data.player.vida.atual
	_dash()
	_check(_player.invulneravel and _player.esquivando, "Invulnerabilidade começa com a esquiva.")
	_check(_player.get_collision_exceptions().has(inimigo), "Player ignora corpo do inimigo.")
	_check(inimigo.get_collision_exceptions().has(_player), "Inimigo ignora corpo do player.")
	_check(_player.get_collision_exceptions().has(corpo_modelo), "Corpos importados no modelo também são ignorados.")
	_check(not _player.get_collision_exceptions().has(piso), "Piso não recebe exceção.")
	_check(_player.collision_layer == camada and _player.collision_mask == mascara, "Camadas permanecem intactas.")
	_player.receive_damage(5)
	_check(Global.save_data.player.vida.atual == vida, "Dano é ignorado durante a esquiva.")
	var rastro := _rastros()[0] as Sprite3D
	var posicao_rastro: Vector3 = rastro.global_position
	_check(rastro.texture == _player.sprite.sprite_frames.get_frame_texture(_player.sprite.animation, _player.sprite.frame), "Rastro congela o frame atual.")
	var novo := _inimigo(Vector3(1.8, 0.35, 0))
	await _quadros(6)
	_check(_player.get_collision_exceptions().has(novo), "Inimigo recém-criado também é ignorado.")
	_check(rastro.global_position.is_equal_approx(posicao_rastro), "Rastro não acompanha o player.")
	_check(_rastros().size() > 1, "Dash deixa várias imagens.")
	novo.queue_free()
	await _quadros(13)
	_check(_player.global_position.x > 1.65, "Dash efetivamente atravessa o inimigo (x=%.2f)." % _player.global_position.x)
	_check(_player.global_position.y > -0.2, "Player não atravessa piso da camada 1.")
	_check(not _player.esquivando and not _player.invulneravel, "Intangibilidade termina com o Dash.")
	_check(not _player.get_collision_exceptions().has(inimigo) and not inimigo.get_collision_exceptions().has(_player), "Exceções temporárias são removidas dos dois corpos.")
	_check(not _player.get_collision_exceptions().has(corpo_modelo), "Colisão do modelo também retorna.")
	_check(_player.get_collision_exceptions().has(protegido), "Exceção pré-existente é preservada.")
	_check(not protegido.get_collision_exceptions().has(_player), "Exceção nova do outro corpo é removida.")
	_player.receive_damage(5)
	_check(Global.save_data.player.vida.atual == vida - 5, "Dano volta após a esquiva.")
	await get_tree().create_timer(0.4).timeout
	_check(_rastros().is_empty(), "Imagens desaparecem e são liberadas.")

	# Porta com máscara/camada 1, exatamente como as portas atuais do mapa.
	_player.global_position = Vector3(0, 0.1, 0)
	inimigo.position = Vector3(5, 0.35, 0)
	var porta := _corpo(StaticBody3D.new(), Vector3(1.0, 0.6, 0), Vector3(0.15, 2, 5), 1)
	await _quadros(5)
	_dash()
	await _quadros(20)
	_check(_player.global_position.x < 0.8, "Porta fechada continua bloqueando a esquiva.")
	_check(not _player.get_collision_exceptions().has(porta), "Porta nunca recebe exceção.")
	porta.queue_free()
	var parede := _corpo(StaticBody3D.new(), Vector3(1.0, 0.6, 0), Vector3(0.15, 2, 5), 3)
	_player.global_position = Vector3(0, 0.1, 0)
	await _quadros(5)
	_dash()
	await _quadros(20)
	_check(_player.global_position.x < 0.8, "Parede na camada 1 e 2 também bloqueia a esquiva.")
	parede.queue_free()
	_player.global_position = Vector3(0, 0.1, 0)
	inimigo.position = Vector3(1.1, 0.35, 0)
	await _quadros(5)
	Input.action_press("move_right")
	await get_tree().create_timer(0.6).timeout
	Input.action_release("move_right")
	_check(_player.global_position.x < 1.0, "Movimento normal volta a colidir com inimigos.")

	# Pausa não consome o tempo de esquiva nem o desaparecimento do rastro.
	_player.global_position = Vector3(0, 0.1, 0)
	_dash()
	get_tree().paused = true
	await get_tree().create_timer(0.35, true).timeout
	_check(_player.esquivando and _player.invulneravel, "Dash respeita pausa.")
	get_tree().paused = false
	await _quadros(20)
	_check(not _player.esquivando, "Dash termina após despausar.")

	# Caso de sobreposição das exceções da esquiva e da corrida do chefe.
	var touro: CharacterBody3D = load("res://Assets/Scripts/Enemies/3D/touro/touro.gd").new()
	touro.player = _player
	touro.add_collision_exception_with(_player)
	touro._permitir_passagem_corrida()
	touro.remove_collision_exception_with(_player)
	touro._permitir_passagem_corrida()
	_check(touro.get_collision_exceptions().has(_player), "Corrida do Touro mantém sua exceção após acabar o Dash.")
	touro._restaurar_colisao_corrida(true)
	_check(not touro.get_collision_exceptions().has(_player), "Fim da corrida remove a exceção do chefe.")
	touro.free()
	print("Dash: %d verificações, %d falhas." % [_testes, _falhas])
	get_tree().quit(0 if _falhas == 0 else 1)
