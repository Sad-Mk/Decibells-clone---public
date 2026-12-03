extends RefCounted
## Limites compartilhados pela Vitrola, pelo Espelho e pelas ondas da Vitrola.
## ItemSpawnArea e uma regiao opcional de configuracao, sem interacao fisica.

const SEGMENTOS_CIRCULARES: int = 32
const CAMINHO_AREA: NodePath = ^"ItemSpawnArea"
const MARGEM_SONATA: float = 0.8


static func obter_limites(room: Node3D) -> PackedVector2Array:
	if not is_instance_valid(room):
		return PackedVector2Array()
	var area_itens := room.get_node_or_null(CAMINHO_AREA)
	if area_itens != null:
		# A CombatArea pode incluir corredores, arquibancadas e piso externo.
		# Um limite explicito sempre tem prioridade, mesmo sem gerador de salas.
		return _poligono_area(area_itens)
	var gerador: Node = room.get("world_generator") as Node
	if is_instance_valid(gerador) and gerador.has_method("get_room_footprint"):
		var limites: PackedVector2Array = gerador.call("get_room_footprint", room)
		if limites.size() >= 3:
			return limites
	return _poligono_area(room.get_node_or_null("CombatArea"))


static func _poligono_area(area: Node) -> PackedVector2Array:
	var pontos := PackedVector2Array()
	if area == null:
		return pontos
	for no in area.find_children("*", "CollisionShape3D", true, false):
		var colisao := no as CollisionShape3D
		var forma: Shape3D = colisao.shape
		if forma == null or colisao.disabled:
			continue
		var transformacao := colisao.global_transform
		if forma is CylinderShape3D or forma is SphereShape3D or forma is CapsuleShape3D:
			# A circunferencia inscrita evita os cantos falsos da antiga AABB.
			# Transforma cada ponto para respeitar a escala e a rotacao da sala.
			var raio: float = float(forma.get("radius"))
			for i in range(SEGMENTOS_CIRCULARES):
				var angulo: float = TAU * float(i) / SEGMENTOS_CIRCULARES
				var p: Vector3 = transformacao * Vector3(cos(angulo) * raio, 0.0, sin(angulo) * raio)
				pontos.append(Vector2(p.x, p.z))
		else:
			var malha: ArrayMesh = forma.get_debug_mesh()
			if malha == null:
				continue
			var caixa: AABB = malha.get_aabb()
			for i in range(8):
				var p: Vector3 = transformacao * caixa.get_endpoint(i)
				pontos.append(Vector2(p.x, p.z))
	return Geometry2D.convex_hull(pontos) if pontos.size() >= 3 else pontos


static func posicao_inicial_permitida(room: Node3D, player: Node3D, ponto: Vector2) -> bool:
	# As reservas sao especificas da regiao de itens; salas normais
	# continuam usando seus limites e regras de colisao anteriores.
	if not is_instance_valid(room):
		return false
	var area_itens := room.get_node_or_null(CAMINHO_AREA)
	if area_itens == null:
		return true
	if is_instance_valid(player):
		var posicao: Vector3 = player.global_position
		if ponto.distance_to(Vector2(posicao.x, posicao.z)) < MARGEM_SONATA:
			return false
	# Distancia em unidades globais: o chefe ainda nao foi instanciado
	# quando Room dispara os eventos de entrada dos itens.
	var reserva: float = maxf(0.0, float(area_itens.get_meta(&"raio_reserva_inimigos", 0.0)))
	var spawns := room.get_node_or_null("SpawnPoints/EnemySpawns")
	if reserva > 0.0 and spawns != null:
		for no in spawns.get_children():
			if no is Marker3D:
				var posicao: Vector3 = no.global_position
				if ponto.distance_to(Vector2(posicao.x, posicao.z)) < reserva:
					return false
	return true
