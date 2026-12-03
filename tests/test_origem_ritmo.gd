extends Node
## Executar: godot --headless --path . res://tests/test_origem_ritmo.tscn

class AlvoTeste extends Node3D:
	var dano_recebido: float = 0.0
	func receive_damage(dano: float, _origem = null, _arma = null) -> void:
		dano_recebido += dano

var _total: int = 0
var _falhas: int = 0
var _jogo: Node3D
var _player: CharacterBody3D


func _ready() -> void:
	_executar.call_deferred()


func _verificar(condicao: bool, mensagem: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		push_error("FALHOU: " + mensagem)


func _perto(atual: float, esperado: float, mensagem: String) -> void:
	_verificar(is_equal_approx(atual, esperado), "%s (%.6f / %.6f)" % [mensagem, atual, esperado])


func _nivel(categoria: String, nivel: int) -> void:
	Global.save_data["melhorias"][categoria] = nivel
	ProgressionManager.melhoria_categoria_alterada.emit(categoria, nivel)


func _raio() -> float:
	return (_player.colisao_trompete.shape as SphereShape3D).radius * _player.colisao_trompete.global_basis.get_scale().x


func _borda_visual(direcao: Vector3) -> float:
	var visual: AnimatedSprite3D = _player.animacao_atk
	var caixa: AABB = visual.get_aabb()
	var menor: float = INF
	for indice in range(8):
		var ponto: Vector3 = visual.global_transform * caixa.get_endpoint(indice)
		menor = minf(menor, direcao.dot(ponto - _player.global_position))
	return menor


func _executar() -> void:
	var dados: Dictionary = Global.save_data.duplicate(true)
	var slot: int = Global.current_slot
	var contando: bool = Global.contando_tempo
	Global.resetar_save_data()
	Global.current_slot = -1
	_jogo = Node3D.new()
	get_tree().root.add_child(_jogo)
	get_tree().current_scene = _jogo
	_player = load("res://Assets/Scenes/Player/Sonata-Player3d.tscn").instantiate()
	_jogo.add_child(_player)
	_player.set_process(false)
	_player.set_physics_process(false)
	_player.set_process_input(false)
	Global.contando_tempo = false
	await _verificar_origem()
	await _verificar_dano()
	await _verificar_faixa()
	_jogo.queue_free()
	await get_tree().process_frame
	Global.save_data = dados
	Global.current_slot = slot
	Global.contando_tempo = contando
	print("Origem e faixa de ritmo: %d verificações, %d falhas." % [_total, _falhas])
	get_tree().quit(0 if _falhas == 0 else 1)


func _verificar_origem() -> void:
	# O último quadro visível é o mais próximo do player; o quadro seguinte é vazio.
	_player.animacao_atk.frame = 4
	await get_tree().process_frame
	for escala in [Vector3.ONE, Vector3.ONE * 1.5]:
		_player.scale = escala
		for angulo in [0.0, PI / 2.0, PI, -0.7]:
			_player.weapon_point.rotation.y = angulo
			_nivel("folego", 0)
			var direcao: Vector3 = _player.weapon_point.global_basis.z.normalized()
			var inicio: float = direcao.dot(_player.colisao_trompete.global_position - _player.global_position) - _raio()
			var visual_inicial: float = _borda_visual(direcao)
			_verificar(inicio > 0.0 and visual_inicial > 0.0, "Ataque base começa na frente do player em todas as miras.")
			for nivel in [1, 100, 1000, 0]:
				_nivel("folego", nivel)
				var borda: float = direcao.dot(_player.colisao_trompete.global_position - _player.global_position) - _raio()
				_perto(borda, inicio, "Borda traseira da hitbox permanece fixa ao aumentar/reduzir Fôlego.")
				_verificar(_borda_visual(direcao) >= visual_inicial - 0.001, "Quadro visível do Trompete não cresce para trás do player.")
				var posicao_visual: Vector3 = _player.animacao_atk.position
				var posicao_colisao: Vector3 = _player.colisao_trompete.position
				_player._atualizar_alcances_melhoria()
				_player._atualizar_alcances_melhoria()
				_verificar(_player.animacao_atk.position.is_equal_approx(posicao_visual) and _player.colisao_trompete.position.is_equal_approx(posicao_colisao), "Reaplicar melhorias não acumula deslocamento.")
	_player.scale = Vector3.ONE
	_player.weapon_point.rotation.y = 0.0
	_nivel("folego", 0)
	_verificar(_player.animacao_atk.position.is_equal_approx(_player.posicao_original_ataque_trompete) and _player.colisao_trompete.position.is_equal_approx(_player.posicao_original_colisao_trompete), "Zerar Fôlego devolve as posições originais da cena.")


func _alvo(posicao: Vector3) -> AlvoTeste:
	var alvo: AlvoTeste = AlvoTeste.new()
	_jogo.add_child(alvo)
	alvo.global_position = posicao
	var area: Area3D = Area3D.new()
	area.add_to_group("hurtbox")
	area.set_meta("owner", alvo)
	var colisao: CollisionShape3D = CollisionShape3D.new()
	var forma: SphereShape3D = SphereShape3D.new()
	forma.radius = 0.05
	colisao.shape = forma
	area.add_child(colisao)
	alvo.add_child(area)
	return alvo


func _verificar_dano() -> void:
	_nivel("folego", 1000)
	var direcao: Vector3 = _player.weapon_point.global_basis.z.normalized()
	var centro: Vector3 = _player.colisao_trompete.global_position
	var frente: AlvoTeste = _alvo(centro - direcao * (_raio() - 1.0))
	var atras: AlvoTeste = _alvo(centro - direcao * (_raio() + 1.0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	CombatManager.attack(_player, _player.hitbox, Global.save_data["weapons"]["trompete"], {"critico": false, "multiplicador": 1.0})
	_verificar(frente.dano_recebido > 0.0, "Trompete ampliado acerta inimigo à frente.")
	_perto(atras.dano_recebido, 0.0, "Mesmo no nível 1.000, Trompete não acerta inimigo atrás do player.")
	frente.queue_free()
	atras.queue_free()
	_nivel("folego", 0)
	await get_tree().process_frame


func _verificar_faixa() -> void:
	var ritmo: CanvasLayer = load("res://Assets/Scenes/UI/hud/sistema-ritmo/RhythmSystem.tscn").instantiate()
	_jogo.add_child(ritmo)
	ritmo.set_process(false)
	var faixa: Control = ritmo.faixa_notas
	_verificar(faixa.clip_contents and faixa.is_ancestor_of(ritmo.notes_container), "Todas as notas são desenhadas dentro do recorte da barra.")
	var esperado: Rect2 = ritmo.fundo_faixa.global_transform * ritmo.fundo_faixa.get_rect()
	_verificar(faixa.get_global_rect().is_equal_approx(esperado), "Recorte acompanha os limites reais da arte da barra.")
	_verificar(faixa.get_global_rect().has_point(ritmo.spawn1.global_position) and faixa.get_global_rect().has_point(ritmo.hit_center.global_position), "Origem e marcador das notas continuam dentro da barra.")
	for nivel in [0, 25, 1000]:
		_nivel("ritmo", nivel)
		var janela: float = ritmo._obter_janela_perfect_segundos()
		var margem: float = maxf(0.6, janela + 0.05)
		var nota: Area2D = load("res://Assets/Scenes/UI/hud/sistema-ritmo/Note.tscn").instantiate()
		ritmo.notes_container.add_child(nota)
		nota.configurar_ritmo(100.0, ritmo.spawn1.global_position, ritmo.hit_center.global_position, 300.0, margem)
		ritmo._scheduled_notes = {"teste": {"note": nota, "target": 100.0, "consumed": false}}
		ritmo._music_time = 100.0 + janela - 0.01
		nota.atualizar_tempo_musica(ritmo._music_time, margem)
		_verificar(ritmo._get_perfect_note() == nota, "Margem ampliada continua aceitando o acerto atrasado.")
		if janela > 1.0:
			_verificar(not faixa.get_global_rect().has_point(nota.global_position) and faixa.is_ancestor_of(nota), "Nota atrasada permanece logicamente válida, mas seu desenho é recortado fora da barra.")
		ritmo._music_time = 100.0 + janela + 0.01
		_verificar(ritmo._get_perfect_note() == null, "Acerto fora da margem temporal continua sendo rejeitado.")
		nota.atualizar_tempo_musica(100.0 + margem + 0.01, margem)
		_verificar(nota.is_queued_for_deletion(), "Nota é removida ao terminar sua margem, sem prender no fim da barra.")
		ritmo._scheduled_notes.clear()
	var fundo: Sprite2D = ritmo.fundo_faixa
	fundo.position += Vector2(12.0, -8.0)
	fundo.scale *= 1.2
	ritmo._atualizar_limites_faixa()
	_verificar(faixa.get_global_rect().is_equal_approx(fundo.global_transform * fundo.get_rect()), "Customizar posição e escala da barra atualiza também o recorte.")
	_nivel("ritmo", 0)
	ritmo.queue_free()
	await get_tree().process_frame
