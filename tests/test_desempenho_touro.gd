extends Node

const ARENA := "res://Assets/Scenes/3D/Mapa/rooms/boss/BOSS-ROOM.tscn"
const Touro = preload("res://Assets/Scripts/Enemies/3D/touro/touro.gd")
const Tomate = preload("res://Assets/Scripts/Enemies/3D/touro/touro_tomate.gd")
const Ondas = preload("res://Assets/Scripts/Enemies/3D/touro/touro_ondas_pisao.gd")


class GeradorTeste:
	extends WorldGenerator3D

	func _ready() -> void:
		generated_root = Node3D.new()
		generated_root.name = "GeneratedMap"
		add_child(generated_root)
		set_process(false)
		set_physics_process(false)


class SonataTeste:
	extends CharacterBody3D
	var morto: bool = false
	var invulneravel: bool = false
	var esquivando: bool = false


class TouroTeste:
	extends Touro
	var impactos_tomates: int = 0
	var danos_ondas: Array[int] = []

	func _ready() -> void:
		vida = vida_max
		set_physics_process(false)

	func _receber_impacto_tomate(_ponto: Vector3, _raio: float, _valor: float) -> bool:
		impactos_tomates += 1
		return true

	func _receber_dano_onda_pisao(_valor: float, indice: int) -> bool:
		danos_ondas.append(indice)
		return true


var verificacoes: int = 0
var falhas: int = 0


func _ready() -> void:
	call_deferred("_run")


func _check(condicao: bool, mensagem: String) -> void:
	verificacoes += 1
	if condicao:
		print("OK: ", mensagem)
	else:
		falhas += 1
		push_error(mensagem)


func _caixa(tamanho: Vector3, posicao: Vector3 = Vector3.ZERO) -> CollisionShape3D:
	var colisao := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tamanho
	colisao.shape = forma
	colisao.position = posicao
	return colisao


func _sala_normal() -> Room:
	var sala := Room.new()
	sala.auto_start_combat = false
	var area := Area3D.new()
	area.name = "CombatArea"
	area.add_child(_caixa(Vector3(8.0, 5.0, 8.0)))
	sala.add_child(area)
	var trigger := Area3D.new()
	trigger.name = "RoomTrigger"
	trigger.monitoring = false
	sala.add_child(trigger)
	var anchor := Marker3D.new()
	anchor.name = "CameraAnchor"
	var camera := Camera3D.new()
	camera.name = "Camera3D"
	anchor.add_child(camera)
	sala.add_child(anchor)
	return sala


func _mapa_colide(mundo: Node3D) -> bool:
	var consulta := PhysicsRayQueryParameters3D.create(Vector3.UP * 3.0, Vector3.DOWN * 3.0, 8)
	return not mundo.get_world_3d().direct_space_state.intersect_ray(consulta).is_empty()


func _testar_arena(mundo: Node3D) -> void:
	var gerador := GeradorTeste.new()
	mundo.add_child(gerador)
	var sala := _sala_normal()
	gerador.generated_root.add_child(sala)
	gerador.spawned_rooms.append(sala)
	gerador.room_footprints[sala] = PackedVector2Array([
		Vector2(-4, -4), Vector2(4, -4), Vector2(4, 4), Vector2(-4, 4),
	])
	gerador.current_room = sala
	sala.ativar_camera()
	var piso := StaticBody3D.new()
	piso.collision_layer = 8
	piso.add_child(_caixa(Vector3(4.0, 0.5, 4.0), Vector3.DOWN))
	gerador.generated_root.add_child(piso)

	var jogador := SonataTeste.new()
	jogador.add_to_group(&"Player3d")
	jogador.add_child(_caixa(Vector3(0.7, 0.6, 0.5), Vector3.UP * 0.3))
	gerador.add_child(jogador)
	gerador.player = jogador
	jogador.position.y = 0.5

	var cena := load(ARENA) as PackedScene
	_check(cena != null, "A cena da arena carrega.")
	if cena == null:
		gerador.queue_free()
		return
	var arena := cena.instantiate() as Room
	arena.auto_start_combat = false
	(arena.get_node("RoomTrigger") as Area3D).monitoring = false
	mundo.add_child(arena)
	arena.global_position = Vector3(200.0, 0.0, 0.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(_mapa_colide(mundo), "O mapa de exploracao comeca ativo na fisica.")
	gerador._process(0.11)
	_check(gerador.generated_root.visible and gerador.generated_root.process_mode != Node.PROCESS_MODE_DISABLED,
		"Sala normal nao suspende o mapa de exploracao.")
	_check(arena.find_children("*", "WorldEnvironment", true, false).is_empty(),
		"A arena nao adiciona um segundo WorldEnvironment com bloom.")
	_check(is_equal_approx(arena.room_camera.fov, 25.0) and arena.room_camera.far <= 90.0,
		"A camera preserva o FOV e limita a distancia de renderizacao.")

	var forma := arena.get_node("CombatArea/CollisionShape3D") as CollisionShape3D
	var cilindro := forma.shape as CylinderShape3D
	var raio := cilindro.radius * forma.global_basis.x.length()
	_check(raio >= 20.0 and raio <= 30.0, "CombatArea cobre a arena sem abranger o mapa inteiro.")
	_check(arena.combat_area.monitoring and not arena.combat_area.monitorable,
		"CombatArea detecta o jogador sem participar das consultas de hitboxes.")

	var luzes: Array[Node] = arena.get_node("Lights").find_children("*", "OmniLight3D", true, false)
	_check(luzes.size() == 7, "Seis luzes locais e uma de preenchimento.")
	var locais: int = 0
	var centro: int = 0
	var todas_leves: bool = true
	for no in luzes:
		var luz := no as OmniLight3D
		todas_leves = todas_leves and not luz.shadow_enabled and luz.get_parent().get_script() == null
		if luz.omni_range <= 11.0:
			locais += 1
		if luz.global_position.distance_to(arena.global_position + Vector3.UP * 0.5) < luz.omni_range:
			centro += 1
	_check(locais == 6 and centro == 1 and todas_leves,
		"Somente o preenchimento ilumina o centro; as tochas nao geram sombras nem atualizam luz por frame.")
	var chamas: Array[Node] = arena.get_node("Lights/Fogos").find_children("*", "MeshInstance3D", true, false)
	_check(chamas.size() == 18, "As seis chamas continuam com suas tres camadas visuais.")
	var spawn := arena.get_node("SpawnPoints/EnemySpawns/EnemySpawnPredefinido") as EnemySpawnPredefinido
	var inimigo := spawn.cena_inimigo.instantiate()
	var detector := inimigo.get_node("DetectionArea") as Area3D
	var raio_antigo := inimigo.get_node("RayCast3D") as RayCast3D
	_check(not detector.monitoring and not detector.monitorable and not raio_antigo.enabled,
		"Os sensores da IA antiga do Touro nao consultam a fisica durante a luta.")
	_check(not inimigo.get("diagnosticar_fisica") and not inimigo.get("mostrar_debug"),
		"Os diagnosticos ficam desativados por padrao.")
	inimigo.free()

	jogador.global_position = (arena.get_node("SpawnPoints/PlayerSpawn/PlayerBSSP") as Marker3D).global_position + Vector3.UP
	arena.ativar_camera()
	await get_tree().physics_frame
	await get_tree().physics_frame
	gerador._process(0.11)
	_check(arena.combat_area.overlaps_body(jogador), "O spawn real esta dentro da CombatArea.")
	_check(luzes.all(func(no: Node) -> bool: return (no as OmniLight3D).visible),
		"A iluminacao da arena liga quando Sonata entra.")
	_check(not gerador.generated_root.visible and gerador.generated_root.process_mode == Node.PROCESS_MODE_DISABLED,
		"O mapa procedural fica oculto e suspenso durante a luta.")
	_check(arena.can_process() and jogador.can_process() and arena.room_camera.is_current(),
		"A suspensao nao afeta a arena, o jogador ou a camera.")
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(not _mapa_colide(mundo), "As colisoes do mapa suspenso saem da simulacao.")

	jogador.global_position = Vector3(0.0, 0.5, 0.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	gerador._process(0.11)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(gerador.generated_root.visible and gerador.generated_root.process_mode == Node.PROCESS_MODE_INHERIT,
		"Ao voltar para uma sala do mapa, a visibilidade e o processamento sao restaurados.")
	_check(sala.room_camera.is_current() and _mapa_colide(mundo),
		"O retorno recupera a camera e as colisoes da exploracao.")
	_check(not arena.combat_area.overlaps_body(jogador),
		"A CombatArea nao detecta um jogador a 200 unidades da arena.")
	arena.queue_free()
	gerador.queue_free()
	await get_tree().process_frame


func _contato_exato(chefe: CharacterBody3D, alvo: CharacterBody3D) -> bool:
	var espaco := chefe.get_world_3d().direct_space_state
	for dono in alvo.get_shape_owners():
		if alvo.is_shape_owner_disabled(dono):
			continue
		for indice in range(alvo.shape_owner_get_shape_count(dono)):
			var consulta := PhysicsShapeQueryParameters3D.new()
			consulta.shape = alvo.shape_owner_get_shape(dono, indice)
			consulta.transform = alvo.global_transform * alvo.shape_owner_get_transform(dono)
			consulta.collision_mask = chefe.collision_layer
			consulta.margin = 0.02
			consulta.exclude = [alvo.get_rid()]
			for contato in espaco.intersect_shape(consulta, 64):
				if contato.get("collider") == chefe:
					return true
	return false


func _testar_contatos(chefe: TouroTeste, jogador: SonataTeste, corpo: CollisionShape3D) -> void:
	# Compara a rejeicao da caixa envolvente com a consulta original, inclusive
	# quando as caixas sao rotacionadas ou uma forma nao e uma caixa.
	chefe.rotation.y = 0.7
	jogador.rotation.y = 0.35
	for deslocamento in [
		Vector3.ZERO, Vector3(0.5, 0.0, 0.5), Vector3(1.9, 0.0, 0.0),
		Vector3(0.0, 0.0, 2.4), Vector3(5.0, 0.0, 0.0), Vector3(0.0, 3.0, 0.0),
	]:
		jogador.global_position = chefe.global_position + deslocamento
		await get_tree().physics_frame
		await get_tree().physics_frame
		_check(chefe._corpo_encosta_player(jogador) == _contato_exato(chefe, jogador),
			"Contato preservado com deslocamento %s." % deslocamento)
	var forma_anterior := corpo.shape
	var esfera := SphereShape3D.new()
	esfera.radius = 0.4
	corpo.shape = esfera
	jogador.global_position = chefe.global_position
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(chefe._corpo_encosta_player(jogador) and _contato_exato(chefe, jogador),
		"Formas que nao sao caixas continuam usando a consulta fisica.")
	corpo.shape = forma_anterior
	jogador.rotation = Vector3.ZERO
	chefe.rotation = Vector3.ZERO
	var hitbox := Area3D.new()
	hitbox.name = "Hitbox_Teste"
	hitbox.monitoring = false
	hitbox.monitorable = false
	hitbox.collision_layer = 0
	hitbox.collision_mask = 0
	hitbox.add_child(_caixa(Vector3.ONE, Vector3(3.0, 0.5, 0.0)))
	chefe.add_child(hitbox)
	var hurtbox := Area3D.new()
	hurtbox.name = "Hurtbox"
	hurtbox.collision_layer = 16
	hurtbox.monitoring = false
	hurtbox.add_child(_caixa(Vector3.ONE * 0.3, Vector3(-2.0, 0.5, 0.0)))
	jogador.add_child(hurtbox)
	jogador.global_position = chefe.global_position + Vector3.RIGHT * 3.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(chefe._player_na_hitbox("Hitbox_Teste"), "A hitbox continua atingindo o corpo do jogador.")
	jogador.global_position = chefe.global_position + Vector3.RIGHT * 5.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(chefe._player_na_hitbox("Hitbox_Teste"),
		"A hitbox continua atingindo uma Hurtbox em camada diferente.")
	jogador.global_position = chefe.global_position + Vector3.RIGHT * 10.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(not chefe._player_na_hitbox("Hitbox_Teste"), "A consulta reutilizada nao mantem um acerto anterior.")
	hitbox.queue_free()
	hurtbox.queue_free()


func _dados_tomate(raio: float, posicao: Vector3) -> Dictionary:
	return {"posicao": posicao, "normal": Vector3.UP, "raio": raio, "dano": 15.0, "aviso": 1.0, "altura": 8.0}


func _testar_tomates(mundo: Node3D, chefe: TouroTeste) -> void:
	var primeiro := Tomate.new()
	var segundo := Tomate.new()
	mundo.add_child(primeiro)
	mundo.add_child(segundo)
	primeiro.iniciar(chefe, _dados_tomate(0.85, chefe.global_position))
	segundo.iniciar(chefe, _dados_tomate(1.5, chefe.global_position + Vector3.RIGHT * 3.0))
	primeiro.set_physics_process(false)
	segundo.set_physics_process(false)
	var modelo1 := primeiro.get_node("TomateVisual") as MeshInstance3D
	var modelo2 := segundo.get_node("TomateVisual") as MeshInstance3D
	var marca1 := primeiro.get_node("MarcaImpacto") as MeshInstance3D
	var marca2 := segundo.get_node("MarcaImpacto") as MeshInstance3D
	_check(modelo1.mesh == modelo2.mesh and modelo1.mesh.get_surface_count() == 2,
		"Os tomates reutilizam uma malha com apenas duas superficies.")
	_check(marca1.mesh == marca2.mesh and marca1.material_override != marca2.material_override,
		"As marcas reutilizam geometria, mas mantem avisos independentes.")
	_check(is_equal_approx(marca1.scale.x, 0.85) and is_equal_approx(marca2.scale.x, 1.5),
		"As marcas continuam usando o raio real de cada impacto.")
	primeiro._physics_process(0.5)
	_check(chefe.impactos_tomates == 0 and modelo1.visible,
		"O aviso nao causa dano antes da queda.")
	primeiro._physics_process(0.51)
	primeiro._physics_process(0.1)
	_check(chefe.impactos_tomates == 1 and not modelo1.visible and modelo2.visible,
		"O tomate causa um unico impacto e nao altera outro tomate.")
	primeiro._physics_process(0.3)
	_check(primeiro.is_queued_for_deletion(), "O tomate ainda desaparece apos o impacto.")
	segundo.queue_free()


func _testar_ondas(mundo: Node3D, chefe: TouroTeste, jogador: SonataTeste) -> void:
	var ondas := Ondas.new()
	mundo.add_child(ondas)
	var nascimentos: Array[int] = []
	ondas.onda_iniciada.connect(func(indice: int, _ponto: Vector3) -> void: nascimentos.append(indice))
	var volumes: Array[Dictionary] = []
	ondas.iniciar(chefe, {
		"posicao": chefe.global_position, "quantidade": 3, "intervalo": 1.2,
		"velocidade": 6.0, "espessura": 0.65, "alcance": 20.0,
		"aberturas": 5, "largura": deg_to_rad(15.0), "alternancia": deg_to_rad(45.0),
		"altura": 0.45, "dano": 37.5, "volumes": volumes, "combate": volumes,
	})
	var onda1 := ondas.get_node("Onda1") as MeshInstance3D
	var onda2 := ondas.get_node("Onda2") as MeshInstance3D
	var onda3 := ondas.get_node("Onda3") as MeshInstance3D
	_check(onda1.mesh == onda2.mesh and onda2.mesh == onda3.mesh,
		"As tres ondas compartilham a malha de anel.")
	var arrays := onda1.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	_check(vertices.size() == 258 and indices.size() == 768,
		"A geometria das ondas e uma faixa circular com 128 segmentos.")
	_check(onda1.custom_aabb.size.x > 41.0 and onda1.material_override != onda2.material_override,
		"A caixa de renderizacao acompanha a expansao e os materiais continuam independentes.")
	var angulo: float = ondas.orientacao_onda(0) + TAU / 10.0
	jogador.global_position = chefe.global_position + Vector3(cos(angulo) * 3.6, 0.0, sin(angulo) * 3.6)
	ondas._posicao_anterior = jogador.global_position
	ondas.avancar(0.5)
	_check(onda1.visible and not onda2.visible and not onda3.visible and nascimentos == [1],
		"A primeira onda aparece sozinha no primeiro intervalo.")
	_check(is_equal_approx(float(onda1.material_override.get_shader_parameter("raio")), 3.0),
		"O raio visual acompanha a mesma velocidade de antes.")
	ondas.avancar(0.9)
	_check(onda2.visible and not onda3.visible and nascimentos == [1, 2] and chefe.danos_ondas.has(1),
		"A segunda onda nasce no tempo certo e o dano da borda continua funcionando.")
	ondas.avancar(1.2)
	_check(onda3.visible and nascimentos == [1, 2, 3], "A terceira onda nasce uma unica vez.")
	ondas.avancar(5.0)
	_check(ondas.terminou and not ondas.visible, "As ondas sao encerradas no final do ataque.")
	ondas.queue_free()


func _run() -> void:
	var mundo := Node3D.new()
	add_child(mundo)
	await _testar_arena(mundo)

	var chefe := TouroTeste.new()
	chefe.add_child(_caixa(Vector3(2.3, 3.0, 4.8), Vector3(0.0, 1.5, 0.55)))
	mundo.add_child(chefe)
	chefe.global_position = Vector3(500.0, 0.0, 0.0)
	chefe._centro = chefe.global_position
	var jogador := SonataTeste.new()
	var corpo := _caixa(Vector3(0.65, 0.5, 0.5), Vector3.UP * 0.3)
	jogador.add_child(corpo)
	mundo.add_child(jogador)
	chefe.player = jogador
	await _testar_contatos(chefe, jogador, corpo)
	_testar_tomates(mundo, chefe)
	_testar_ondas(mundo, chefe, jogador)
	await get_tree().process_frame
	mundo.queue_free()
	await get_tree().process_frame
	print("DESEMPENHO TOURO: %d verificacoes, %d falhas" % [verificacoes, falhas])
	get_tree().quit(1 if falhas > 0 else 0)
