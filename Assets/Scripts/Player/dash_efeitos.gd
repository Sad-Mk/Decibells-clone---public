extends RefCounted
## Efeitos temporários da esquiva, sem modificar as camadas do mapa.

var _excecoes_player: Array[PhysicsBody3D] = []
var _excecoes_inimigos: Array[PhysicsBody3D] = []
var _saidas: Dictionary[PhysicsBody3D, Callable] = {}
var _tempo_rastro := 0.0
var _ultima_posicao_rastro := Vector3.ZERO


func iniciar(jogador: CharacterBody3D, sprite: AnimatedSprite3D, cor: Color, duracao: float) -> void:
	_tempo_rastro = 0.0
	_ultima_posicao_rastro = sprite.global_position
	atualizar_colisoes(jogador)
	_criar_rastro(jogador, sprite, cor, duracao)


func atualizar_colisoes(jogador: CharacterBody3D) -> void:
	# Inclui inimigos gerados durante o Dash. As duas direções são necessárias:
	# tanto o movimento do player quanto o dos inimigos devem ignorar o contato.
	for no in jogador.get_tree().get_nodes_in_group(&"inimigos"):
		var inimigo := no as PhysicsBody3D
		if not is_instance_valid(inimigo) or inimigo == jogador or inimigo.is_queued_for_deletion():
			continue
		_ignorar_corpo(jogador, inimigo)
		# O modelo 3D do Touro também pode ter corpos físicos importados.
		for filho in inimigo.find_children("*", "PhysicsBody3D", true, false):
			_ignorar_corpo(jogador, filho as PhysicsBody3D)


func _ignorar_corpo(jogador: CharacterBody3D, corpo: PhysicsBody3D) -> void:
	if not is_instance_valid(corpo) or corpo.is_queued_for_deletion():
		return
	if not jogador.get_collision_exceptions().has(corpo):
		jogador.add_collision_exception_with(corpo)
		if not _excecoes_player.has(corpo):
			_excecoes_player.append(corpo)
	if not corpo.get_collision_exceptions().has(jogador):
		corpo.add_collision_exception_with(jogador)
		if not _excecoes_inimigos.has(corpo):
			_excecoes_inimigos.append(corpo)
	if (_excecoes_player.has(corpo) or _excecoes_inimigos.has(corpo)) and not _saidas.has(corpo):
		# Remove a exceção antes da liberação do RID no Jolt (por exemplo,
		# se o Manto matar o inimigo ao atravessá-lo).
		var callback := _ao_corpo_sair.bind(jogador, corpo)
		_saidas[corpo] = callback
		corpo.tree_exiting.connect(callback, CONNECT_ONE_SHOT)


func _ao_corpo_sair(jogador: CharacterBody3D, corpo: PhysicsBody3D) -> void:
	_saidas.erase(corpo)
	if _excecoes_player.has(corpo):
		jogador.remove_collision_exception_with(corpo)
		_excecoes_player.erase(corpo)
	if _excecoes_inimigos.has(corpo):
		corpo.remove_collision_exception_with(jogador)
		_excecoes_inimigos.erase(corpo)


func encerrar(jogador: CharacterBody3D) -> void:
	# Só remove exceções criadas por este Dash. Outras mecânicas podem ter
	# suas próprias exceções de colisão.
	for inimigo in _excecoes_player:
		if is_instance_valid(inimigo):
			jogador.remove_collision_exception_with(inimigo)
	for inimigo in _excecoes_inimigos:
		if is_instance_valid(inimigo):
			inimigo.remove_collision_exception_with(jogador)
	for corpo in _saidas:
		if is_instance_valid(corpo) and corpo.tree_exiting.is_connected(_saidas[corpo]):
			corpo.tree_exiting.disconnect(_saidas[corpo])
	_saidas.clear()
	_excecoes_player.clear()
	_excecoes_inimigos.clear()


func atualizar_rastro(jogador: CharacterBody3D, sprite: AnimatedSprite3D, delta: float, intervalo: float, cor: Color, duracao: float) -> void:
	_tempo_rastro += delta
	# Não empilha várias silhuetas no mesmo lugar ao esquivar contra uma parede.
	if _tempo_rastro < intervalo or sprite.global_position.distance_to(_ultima_posicao_rastro) < 0.12:
		return
	_tempo_rastro = fmod(_tempo_rastro, intervalo)
	_ultima_posicao_rastro = sprite.global_position
	_criar_rastro(jogador, sprite, cor, duracao)


func _criar_rastro(jogador: CharacterBody3D, sprite: AnimatedSprite3D, cor: Color, duracao: float) -> void:
	if not sprite.is_visible_in_tree() or sprite.sprite_frames == null:
		return
	var textura := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if textura == null:
		return
	var rastro := Sprite3D.new()
	rastro.name = "DashAfterimage"
	rastro.texture = textura
	rastro.centered = sprite.centered
	rastro.offset = sprite.offset
	rastro.pixel_size = sprite.pixel_size
	rastro.axis = sprite.axis
	rastro.billboard = sprite.billboard
	rastro.flip_h = sprite.flip_h
	rastro.flip_v = sprite.flip_v
	rastro.texture_filter = sprite.texture_filter
	rastro.double_sided = sprite.double_sided
	rastro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rastro.modulate = cor
	rastro.shaded = false
	rastro.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	rastro.render_priority = maxi(-128, sprite.render_priority - 1)
	# A imagem conserva o frame e o transform exatos, independente do player.
	rastro.top_level = true
	jogador.add_child(rastro, true)
	rastro.global_transform = sprite.global_transform
	var tween := rastro.create_tween()
	tween.tween_property(rastro, "modulate:a", 0.0, duracao)
	tween.tween_callback(rastro.queue_free)
