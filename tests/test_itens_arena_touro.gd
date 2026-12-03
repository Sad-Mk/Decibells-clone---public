extends Node
## godot --headless --path . res://tests/test_itens_arena_touro.tscn

const ARENA := "res://Assets/Scenes/3D/Mapa/rooms/boss/BOSS-ROOM.tscn"
const LIMITES_ITENS = preload("res://Assets/Scripts/Itens/LimitesItensSala.gd")


class SonataTeste:
	extends CharacterBody3D
	signal ataque_espelhavel(instrumento: StringName, arma: Dictionary, timing: Dictionary)
	var morto: bool = false
	var colisao_pandeiro: CollisionShape3D


class GeradorTeste:
	extends Node
	var poligono: PackedVector2Array

	func get_room_footprint(_sala: Node3D) -> PackedVector2Array:
		return poligono


class SalaTeste:
	extends Node3D
	var world_generator: Node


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


func _xz(posicao: Vector3) -> Vector2:
	return Vector2(posicao.x, posicao.z)


func _caixa(tamanho: Vector3) -> CollisionShape3D:
	var colisao := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tamanho
	colisao.shape = forma
	return colisao


func _criar_jogador(mundo: Node3D, posicao: Vector3) -> SonataTeste:
	var jogador := SonataTeste.new()
	jogador.add_to_group("Player3d")
	var corpo := _caixa(Vector3(0.65, 0.5, 0.5))
	corpo.position.y = 0.3
	jogador.add_child(corpo)
	var ataque := Area3D.new()
	ataque.collision_layer = 0
	ataque.collision_mask = 0
	ataque.monitoring = false
	ataque.monitorable = false
	var colisao := CollisionShape3D.new()
	var esfera := SphereShape3D.new()
	esfera.radius = 1.5
	colisao.shape = esfera
	jogador.colisao_pandeiro = colisao
	ataque.add_child(colisao)
	jogador.add_child(ataque)
	mundo.add_child(jogador)
	jogador.global_position = posicao
	return jogador


func _tem_apoio(vitrola: VitrolaObjeto, arena: Room, jogador: SonataTeste) -> bool:
	var origem: Vector3 = vitrola.global_position
	var consulta := PhysicsRayQueryParameters3D.create(origem + Vector3.UP * 0.1, origem + Vector3.DOWN * 0.5, vitrola.collision_mask)
	consulta.exclude = [vitrola.get_rid(), jogador.get_rid()]
	var apoio := vitrola.get_world_3d().direct_space_state.intersect_ray(consulta)
	return not apoio.is_empty() and apoio["collider"] is StaticBody3D and arena.is_ancestor_of(apoio["collider"]) and absf(origem.y - (apoio["position"] as Vector3).y - 0.02) < 0.05


func _fora_das_reservas(item: Node3D, jogador: SonataTeste, chefe: Marker3D) -> bool:
	var p: Vector2 = _xz(item.global_position)
	return p.distance_to(_xz(jogador.global_position)) >= 0.8 and p.distance_to(_xz(chefe.global_position)) >= 3.7


func _testar_limites_normais(mundo: Node3D, jogador: SonataTeste) -> void:
	var sala := SalaTeste.new()
	sala.position = Vector3(500.0, 0.0, 0.0)
	sala.rotation.y = PI / 4.0
	var area := Area3D.new()
	area.name = "CombatArea"
	area.add_child(_caixa(Vector3(8.0, 4.0, 6.0)))
	sala.add_child(area)
	mundo.add_child(sala)
	var limites := EspelhosSala.obter_limites(sala)
	_check(limites.size() >= 4 and Geometry2D.is_point_in_polygon(_xz(sala.global_position), limites),
		"Salas normais ainda usam a CombatArea rotacionada quando nao ha gerador.")
	var gerador := GeradorTeste.new()
	gerador.poligono = PackedVector2Array([Vector2(1, 1), Vector2(2, 1), Vector2(2, 2), Vector2(1, 2)])
	sala.add_child(gerador)
	sala.world_generator = gerador
	_check(EspelhosSala.obter_limites(sala) == gerador.poligono,
		"Salas com gerador preservam o footprint procedural.")
	sala.world_generator = null
	var piso := StaticBody3D.new()
	piso.position.y = -0.1
	piso.add_child(_caixa(Vector3(8.0, 0.2, 6.0)))
	sala.add_child(piso)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var espelho_livre := EspelhosSala.CENA.instantiate() as EspelhoEstranho
	sala.add_child(espelho_livre)
	_check(espelho_livre.configurar(jogador, limites, 0.3, 2.0) and espelho_livre._dentro(espelho_livre.global_position),
		"Espelho continua nascendo nas salas retangulares.")
	espelho_livre.queue_free()
	var vitrola_livre := VitrolaSala.CENA.instantiate() as VitrolaObjeto
	sala.add_child(vitrola_livre)
	_check(vitrola_livre.configurar(jogador, sala, {"copias": 1, "golpes_restantes": 3})
		and Geometry2D.is_point_in_polygon(_xz(vitrola_livre.global_position), limites),
		"Vitrola continua nascendo no piso das salas retangulares.")
	vitrola_livre.queue_free()
	await get_tree().process_frame

	var bloqueio := StaticBody3D.new()
	bloqueio.add_child(_caixa(Vector3(20.0, 3.0, 20.0)))
	sala.add_child(bloqueio)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var espelho := EspelhosSala.CENA.instantiate() as EspelhoEstranho
	sala.add_child(espelho)
	_check(not espelho.configurar(jogador, limites, 0.3, 2.0),
		"Sem ponto livre, o espelho nao usa mais um centro bloqueado como fallback.")
	sala.queue_free()
	await get_tree().process_frame


func _run() -> void:
	var dados_originais: Dictionary = Global.save_data.duplicate(true)
	var slot_original: int = Global.current_slot
	Global.current_slot = -1
	Global.save_data["inventory"] = {"itens": ["espelho_estranho", "vitrola"]}
	Global.save_data["run"] = {"seed": 12345, "andar": {"numero": 1}}
	var mundo := Node3D.new()
	add_child(mundo)
	var cena := load(ARENA) as PackedScene
	var arena := cena.instantiate() as Room
	arena.auto_start_combat = false
	(arena.get_node("RoomTrigger") as Area3D).monitoring = false
	arena.position = Vector3(200.0, 0.0, -150.0)
	arena.rotation.y = PI / 7.0
	mundo.add_child(arena)
	var spawn := arena.get_node("SpawnPoints/PlayerSpawn/PlayerBSSP") as Marker3D
	var chefe := arena.get_node("SpawnPoints/EnemySpawns/EnemySpawnPredefinido") as Marker3D
	var jogador := _criar_jogador(mundo, Vector3(spawn.global_position.x, 0.05, spawn.global_position.z))
	await get_tree().physics_frame
	await get_tree().physics_frame

	var area := arena.get_node("ItemSpawnArea") as Area3D
	var forma := area.get_node("CollisionShape3D") as CollisionShape3D
	var centro := _xz(forma.global_position)
	var raio: float = (forma.shape as CylinderShape3D).radius * forma.global_basis.x.length()
	var limites := EspelhosSala.obter_limites(arena)
	_check(area.collision_layer == 0 and area.collision_mask == 0 and not area.monitoring and not area.monitorable,
		"ItemSpawnArea e apenas uma referencia, sem colisoes ou sinais fisicos.")
	_check(limites.size() >= 32 and limites.size() <= 64 and is_equal_approx(raio, 11.9),
		"O limite circular usa escala global e cabe no shader de aviso da Vitrola.")
	_check(Geometry2D.is_point_in_polygon(centro, limites)
		and not Geometry2D.is_point_in_polygon(centro + Vector2(raio * 0.9, raio * 0.9), limites)
		and not Geometry2D.is_point_in_polygon(centro + Vector2(18.0, 0.0), limites),
		"O poligono nao inclui os cantos da AABB nem o piso externo da arena.")
	var nav := arena.get_node("NavigationRegion3D") as NavigationRegion3D
	var pontos_nav := PackedVector2Array()
	for p in nav.navigation_mesh.get_vertices():
		pontos_nav.append(_xz(nav.global_transform * p))
	var contorno_nav := Geometry2D.convex_hull(pontos_nav)
	var navegavel: bool = true
	for p in limites:
		navegavel = navegavel and Geometry2D.is_point_in_polygon(p, contorno_nav)
	_check(navegavel,
		"Toda a regiao dos itens fica dentro do contorno navegavel da arena.")
	var gerador := GeradorTeste.new()
	gerador.poligono = PackedVector2Array([centro + Vector2(-50, -50), centro + Vector2(50, -50), centro + Vector2(50, 50), centro + Vector2(-50, 50)])
	mundo.add_child(gerador)
	arena.world_generator = gerador
	_check(EspelhosSala.obter_limites(arena) == limites,
		"O limite dedicado prevalece mesmo se houver um footprint maior.")
	arena.world_generator = null

	arena._on_room_trigger_body_entered(jogador)
	var gerente_espelhos := jogador.get_meta(EspelhosSala.META) as EspelhosSala
	var gerente_vitrola := jogador.get_meta(VitrolaSala.META) as VitrolaSala
	var entrou: bool = not gerente_espelhos.espelhos.is_empty() and is_instance_valid(gerente_vitrola.vitrola)
	_check(entrou, "O evento de entrada real da arena cria os dois itens.")
	if entrou:
		var primeiro_espelho: CharacterBody3D = gerente_espelhos.espelhos[0]
		var primeira_vitrola: CharacterBody3D = gerente_vitrola.vitrola
		arena._on_room_trigger_body_entered(jogador)
		_check(gerente_espelhos.espelhos[0] == primeiro_espelho and gerente_vitrola.vitrola == primeira_vitrola,
			"Repetir o evento de entrada nao duplica os itens.")

	var todos_nasceram: bool = true
	var todos_dentro: bool = true
	var todos_reservas: bool = true
	var todos_apoio: bool = true
	var espelho: EspelhoEstranho
	var vitrola: VitrolaObjeto
	for i in range(24):
		EspelhosSala.entrar_sala(arena, jogador, true)
		VitrolaSala.entrar_sala(arena, jogador, true)
		var espelhos := jogador.get_meta(EspelhosSala.META) as EspelhosSala
		var vitrolas := jogador.get_meta(VitrolaSala.META) as VitrolaSala
		if espelhos.espelhos.is_empty() or not is_instance_valid(vitrolas.vitrola):
			todos_nasceram = false
			break
		espelho = espelhos.espelhos[0] as EspelhoEstranho
		vitrola = vitrolas.vitrola as VitrolaObjeto
		espelho.set_physics_process(false)
		vitrola.set_physics_process(false)
		todos_dentro = todos_dentro and espelho.get_parent() == arena and vitrola.get_parent() == arena and espelho._dentro(espelho.global_position) and Geometry2D.is_point_in_polygon(_xz(vitrola.global_position), limites)
		todos_reservas = todos_reservas and _fora_das_reservas(espelho, jogador, chefe) and _fora_das_reservas(vitrola, jogador, chefe)
		await get_tree().physics_frame
		await get_tree().physics_frame
		todos_apoio = todos_apoio and _tem_apoio(vitrola, arena, jogador)
	_check(todos_nasceram, "Os dois itens nasceram nas 24 repeticoes de entrada.")
	_check(todos_dentro, "Nenhum item apareceu fora da arena, inclusive rotacionada e transladada.")
	_check(todos_reservas, "Os spawns evitam o Sonata e o ponto inicial do Touro.")
	_check(todos_apoio, "Todas as Vitrolas ficaram apoiadas no piso da arena.")
	if is_instance_valid(vitrola):
		var atracao := vitrola.get_node("Efeitos/Atracao") as MeshInstance3D
		_check(int((atracao.material_override as ShaderMaterial).get_shader_parameter("quantidade_limites")) == limites.size(),
			"As ondas da Vitrola tambem usam o limite interno da arena.")

	var estado: Dictionary = {"copias": 1, "golpes_restantes": 2, "posicao": {"x": centro.x + 18.0, "y": 0.02, "z": centro.y}}
	var recuperada := VitrolaSala.CENA.instantiate() as VitrolaObjeto
	arena.add_child(recuperada)
	var recuperou: bool = recuperada.configurar(jogador, arena, estado)
	_check(recuperou and Geometry2D.is_point_in_polygon(_xz(recuperada.global_position), limites)
		and int(estado["golpes_restantes"]) == 2 and not is_equal_approx(float(estado["posicao"]["x"]), centro.x + 18.0),
		"Uma posicao salva no exterior e corrigida sem restaurar os golpes da Vitrola.")
	recuperada.queue_free()
	await get_tree().process_frame

	if is_instance_valid(espelho):
		espelho.global_position = Vector3(centro.x + raio - 0.55, jogador.global_position.y, centro.y)
		espelho.direcao = Vector3.RIGHT
		espelho.velocidade = 2.0
		espelho._physics_process(0.5)
		_check(espelho.direcao.x < 0.0 and espelho._dentro(espelho.global_position),
			"O espelho rebate no limite interno em vez de fugir para as arquibancadas.")
		var movimento_seguro: bool = true
		for i in range(300):
			espelho._physics_process(0.1)
			movimento_seguro = movimento_seguro and espelho._dentro(espelho.global_position)
		_check(movimento_seguro, "O espelho permanece dentro da arena durante 30 segundos simulados.")
	await _testar_limites_normais(mundo, jogador)
	mundo.queue_free()
	await get_tree().process_frame
	Global.save_data = dados_originais
	Global.current_slot = slot_original
	print("ITENS ARENA TOURO: %d verificacoes, %d falhas" % [verificacoes, falhas])
	get_tree().quit(1 if falhas > 0 else 0)
