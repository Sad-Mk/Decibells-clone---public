class_name VitrolaObjeto
extends CharacterBody3D

const LIMITES_ITENS = preload("res://Assets/Scripts/Itens/LimitesItensSala.gd")

@export var altura_visual: float = 0.7
@export var distancia_das_bordas: float = 1.0
@export var intervalo_dano: float = 1.0

@onready var efeitos: EfeitosVitrola = $Efeitos

var morto: bool = false
var jogador: Node3D
var sala: Node3D
var estado: Dictionary
var dano_por_segundo: float = 6.0
var raio_dano: float = 0.0
var raio_atracao: float = 0.0
var _efeito: Dictionary
var _tempo_dano: float = 0.0
var _tempo_atracao: float = 0.0
var _tempo_audio: float = 0.0
var _faixa: AudioStream


func configurar(player: Node3D, room: Node3D, dados: Dictionary) -> bool:
	jogador = player
	sala = room
	estado = dados
	global_basis = Basis.IDENTITY
	_efeito = InventarioManager.obter_efeito_vitrola(int(estado["copias"]))
	dano_por_segundo = float(_efeito["dano_por_segundo"])
	if not _posicionar():
		return false
	_atualizar_raios()
	efeitos.definir_sala(sala)
	ProgressionManager.melhoria_categoria_alterada.connect(_melhoria_alterada)
	var visual: AnimatedSprite3D = $Visual
	if visual.sprite_frames == null:
		visual.sprite_frames = InventarioManager.CATALOGO.obter_item(&"vitrola").sprite_frames
	if visual.sprite_frames != null:
		var animacao: StringName = &"Vitrola" if visual.sprite_frames.has_animation(&"Vitrola") else visual.sprite_frames.get_animation_names()[0]
		visual.play(animacao)
		var textura: Texture2D = visual.sprite_frames.get_frame_texture(animacao, 0)
		if textura != null:
			visual.pixel_size = altura_visual / maxf(1.0, textura.get_height())
	$Musica.finished.connect(_atualizar_audio)
	_atualizar_audio()
	return true


func _posicionar() -> bool:
	var limites: PackedVector2Array = LIMITES_ITENS.obter_limites(sala)
	if limites.size() < 3:
		return false
	var caixa: Rect2 = Rect2(limites[0], Vector2.ZERO)
	for p in limites:
		caixa = caixa.expand(p)
	# Usa o apoio sob Sonata como referência do piso, inclusive se ele estiver no ar.
	var referencia: float = jogador.global_position.y
	var sob_jogador: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(jogador.global_position + Vector3.UP * 0.1, jogador.global_position + Vector3.DOWN * 20.0, collision_mask)
	sob_jogador.exclude = [get_rid(), jogador.get_rid()]
	var apoio_jogador: Dictionary = get_world_3d().direct_space_state.intersect_ray(sob_jogador)
	if not apoio_jogador.is_empty() and apoio_jogador["collider"] is StaticBody3D:
		referencia = Vector3(apoio_jogador["position"]).y
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	for tentativa in range(200):
		var p: Vector2 = Vector2(rng.randf_range(caixa.position.x, caixa.end.x), rng.randf_range(caixa.position.y, caixa.end.y))
		if tentativa == 0 and estado.get("posicao") is Dictionary:
			p = Vector2(float(estado["posicao"].get("x", caixa.get_center().x)), float(estado["posicao"].get("z", caixa.get_center().y)))
		if not Geometry2D.is_point_in_polygon(p, limites) or not LIMITES_ITENS.posicao_inicial_permitida(sala, jogador, p):
			continue
		var margem: float = distancia_das_bordas if tentativa < 100 else 0.35
		var livre: bool = true
		for i in range(limites.size()):
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, limites[i], limites[(i + 1) % limites.size()])) < margem:
				livre = false
		if not livre:
			continue
		var origem: Vector3 = Vector3(p.x, referencia + 2.0, p.y)
		var consulta: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origem, origem + Vector3.DOWN * 5.0, collision_mask)
		consulta.exclude = [get_rid(), jogador.get_rid()]
		var apoio: Dictionary = get_world_3d().direct_space_state.intersect_ray(consulta)
		if apoio.is_empty() or not apoio["collider"] is StaticBody3D or Vector3(apoio["normal"]).dot(Vector3.UP) < 0.7:
			continue
		var posicao: Vector3 = apoio["position"] + Vector3.UP * 0.02
		if absf(posicao.y - 0.02 - referencia) > 0.05:
			continue
		var teste: Transform3D = global_transform
		teste.origin = posicao
		if test_move(teste, Vector3.ZERO, null, safe_margin, true):
			continue
		global_position = posicao
		estado["posicao"] = {"x": posicao.x, "y": posicao.y, "z": posicao.z}
		return true
	return false


func _melhoria_alterada(_categoria: String, _nivel: int) -> void:
	_atualizar_raios()


func _atualizar_raios() -> void:
	var colisao: CollisionShape3D = jogador.get("colisao_pandeiro") as CollisionShape3D
	if colisao != null and colisao.shape is SphereShape3D:
		raio_dano = (colisao.shape as SphereShape3D).radius * absf(colisao.global_basis.get_scale().x) * float(_efeito["raio_multiplicador"])
		raio_atracao = raio_dano * float(_efeito["atracao_multiplicador"])
		efeitos.definir_raios(raio_dano, raio_atracao)


func _inimigo_valido(inimigo: Node) -> bool:
	return is_instance_valid(inimigo) and inimigo is CharacterBody3D and not inimigo.is_queued_for_deletion() and inimigo.get("morto") != true and VitrolaSala.pertence_sala(inimigo, sala)


func _distancia(inimigo: Node3D) -> float:
	var delta: Vector3 = inimigo.global_position - global_position
	delta.y = 0.0
	return delta.length()


func atualizar_atracao() -> void:
	if morto:
		return
	for inimigo in get_tree().get_nodes_in_group("inimigos"):
		if not _inimigo_valido(inimigo) or _distancia(inimigo) > raio_atracao:
			continue
		var ia: EnemyAI = inimigo.get_node_or_null("EnemyAI") as EnemyAI
		if ia != null:
			ia.focar_vitrola(self)


func aplicar_dano(tempo: float) -> void:
	if morto:
		return
	for inimigo in get_tree().get_nodes_in_group("inimigos"):
		if _inimigo_valido(inimigo) and _distancia(inimigo) <= raio_dano and inimigo.has_method("receive_damage"):
			# O dano da própria Vitrola não provoca o foco de Sonata.
			inimigo.call("receive_damage", dano_por_segundo * tempo, null, {"tipo": "item", "id": "vitrola"})


func receive_damage(dano: float, origem: Node = null, _arma: Variant = null) -> void:
	# Interface dos alvos dos inimigos; ataques de Sonata não quebram a Vitrola.
	if dano > 0.0 and is_instance_valid(origem) and origem.is_in_group("inimigos"):
		receber_golpe(origem)


func receber_golpe(inimigo: Node) -> void:
	if morto or not is_instance_valid(inimigo) or not inimigo.is_in_group("inimigos"):
		return
	estado["golpes_restantes"] = maxi(0, int(estado["golpes_restantes"]) - 1)
	if int(estado["golpes_restantes"]) == 0:
		morto = true
		$Musica.stop()
		_liberar_foco()
		queue_free()


func _liberar_foco() -> void:
	for inimigo in get_tree().get_nodes_in_group("inimigos"):
		var ia: EnemyAI = inimigo.get_node_or_null("EnemyAI") as EnemyAI
		if ia != null:
			ia.largar_vitrola(self)


func _physics_process(delta: float) -> void:
	if morto:
		return
	if not is_instance_valid(jogador) or jogador.get("morto") == true:
		queue_free()
		return
	_tempo_atracao += delta
	if _tempo_atracao >= 0.1:
		_tempo_atracao = 0.0
		atualizar_atracao()
	_tempo_dano += delta
	var intervalo: float = maxf(0.1, intervalo_dano)
	while _tempo_dano >= intervalo:
		_tempo_dano -= intervalo
		aplicar_dano(intervalo)
		efeitos.pulsar()


func _process(delta: float) -> void:
	_tempo_audio += delta
	if _tempo_audio >= 0.25:
		_tempo_audio = 0.0
		_atualizar_audio()


func _atualizar_audio() -> void:
	if morto or not AudioManager.has_method("obter_audio_vitrola"):
		return
	var dados: Dictionary = AudioManager.call("obter_audio_vitrola", StringName(Global.save_data["weapons"]["ativa"]))
	var faixa: AudioStream = dados.get("stream") as AudioStream
	if faixa == null:
		$Musica.stop()
		_faixa = null
		return
	if faixa != _faixa or not $Musica.playing:
		_faixa = faixa
		$Musica.stream = faixa
		$Musica.play(float(dados.get("posicao", 0.0)))


func _exit_tree() -> void:
	_liberar_foco()
