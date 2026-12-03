extends Node3D
## Indicadores visuais para as saídas da sala atual. Não criam colisões nem
## alteram o material original do modelo, inclusive nas portas animadas.

const GLOW_SHADER = preload("res://Assets/Scripts/Systems/RoomConfig/3D/door_highlight.gdshader")
const DIRECTIONS = {
	"North": Vector3(0, 0, -1),
	"East": Vector3(1, 0, 0),
	"South": Vector3(0, 0, 1),
	"West": Vector3(-1, 0, 0)
}

# Dimensões do vão nas salas sem uma porta física (START, terminais).
const DEFAULT_WIDTH := 1.40
const DEFAULT_HEIGHT := 1.98
const ARC_INSET := 0.18
const ARC_RADIUS_MARGIN := 0.18
const ARC_GLOW_HALF_WIDTH := 0.14
const ARC_SEGMENTS := 32
const ARROW_HEIGHT := 0.13
const ARROW_OPACITY := 0.55

var _room: Room
var _directions: Array = []
var _frame_material: ShaderMaterial
var _arrow_material: StandardMaterial3D


static func tem_combate(room: Room) -> bool:
	return room.combat_room and room.auto_start_combat and is_instance_valid(room.room_trigger)


static func sala_concluida(room: Room) -> bool:
	if room.is_cleared():
		return true
	# Uma sala sem combate é concluída assim que o jogador a visita.
	return not tem_combate(room) and room.explored


func _ready() -> void:
	add_to_group(&"footprint_ignore")
	_frame_material = ShaderMaterial.new()
	_frame_material.shader = GLOW_SHADER
	_arrow_material = StandardMaterial3D.new()
	_arrow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arrow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_arrow_material.albedo_color = Color(1.0, 1.0, 1.0, ARROW_OPACITY)
	_arrow_material.cull_mode = BaseMaterial3D.CULL_DISABLED


func limpar() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_room = null
	_directions.clear()


func atualizar(room: Room, portas: Dictionary) -> void:
	if not is_instance_valid(room) or room._doors_locked or room.state == Room.RoomState.ACTIVE:
		limpar()
		return

	var directions: Array = portas.keys()
	directions.sort()
	# A consulta é barata e pode ocorrer enquanto o jogador permanece na sala.
	# Só reconstruímos as malhas quando a sala ou as saídas mudarem.
	if room == _room and directions == _directions:
		return

	limpar()
	_room = room
	_directions = directions
	global_transform = room.global_transform

	for direction in directions:
		if not DIRECTIONS.has(direction):
			continue
		var marker := portas[direction] as Marker3D
		if is_instance_valid(marker):
			_criar_indicador(room, direction, marker)


func _criar_indicador(room: Room, direction: String, marker: Marker3D) -> void:
	var outward: Vector3 = DIRECTIONS[direction]
	var tangent := Vector3(-outward.z, 0.0, outward.x)
	var door_pos := room.to_local(marker.global_position)
	var width := DEFAULT_WIDTH
	var height := DEFAULT_HEIGHT
	var bottom := door_pos.y

	# O marcador indica a conexão entre salas; a colisão da porta indica
	# o tamanho e a posição reais do vão (mesmo desativada durante exploração).
	var physical := room.get_node_or_null("PhysicalDoors/Portas/" + direction)
	if physical != null:
		for child in physical.get_children():
			var collider := child as CollisionShape3D
			if collider == null or not collider.shape is BoxShape3D:
				continue
			var relative := room.global_transform.affine_inverse() * collider.global_transform
			var size := (collider.shape as BoxShape3D).size
			width = _project_size(relative.basis, size, tangent)
			height = _project_size(relative.basis, size, Vector3.UP)
			door_pos = relative.origin
			bottom = door_pos.y - height * 0.5
			break

	# Semicírculo luminoso no piso, com as duas pontas junto à porta
	# e a curva voltada para o interior da sala.
	var arc_center := Vector3(door_pos.x, bottom + ARROW_HEIGHT, door_pos.z) - outward * ARC_INSET
	var arc_radius := width * 0.5 + ARC_RADIUS_MARGIN
	var arc := ImmediateMesh.new()
	arc.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _frame_material)
	for i in range(ARC_SEGMENTS):
		var a := PI * float(i) / float(ARC_SEGMENTS)
		var b := PI * float(i + 1) / float(ARC_SEGMENTS)
		var radial_a := tangent * cos(a) - outward * sin(a)
		var radial_b := tangent * cos(b) - outward * sin(b)
		var inner_a := arc_center + radial_a * (arc_radius - ARC_GLOW_HALF_WIDTH)
		var outer_a := arc_center + radial_a * (arc_radius + ARC_GLOW_HALF_WIDTH)
		var inner_b := arc_center + radial_b * (arc_radius - ARC_GLOW_HALF_WIDTH)
		var outer_b := arc_center + radial_b * (arc_radius + ARC_GLOW_HALF_WIDTH)
		_glow_vertex(arc, inner_a, Vector2(0, 0))
		_glow_vertex(arc, outer_a, Vector2(1, 0))
		_glow_vertex(arc, outer_b, Vector2(1, 1))
		_glow_vertex(arc, inner_a, Vector2(0, 0))
		_glow_vertex(arc, outer_b, Vector2(1, 1))
		_glow_vertex(arc, inner_b, Vector2(0, 1))
	arc.surface_end()
	_add_mesh("Brilho_" + direction, arc)

	# Uma seta no piso aponta do centro da sala para essa saída.
	var center := _room_center(room)
	center.y = bottom + ARROW_HEIGHT
	var target := Vector3(door_pos.x, center.y, door_pos.z)
	var distance := center.distance_to(target)
	if distance < 0.5:
		return
	var forward := (target - center).normalized()
	var side := Vector3(-forward.z, 0.0, forward.x)
	var start := center + forward * minf(0.65, distance * 0.18)
	var length := minf(clampf(distance * 0.20, 0.65, 1.15), distance * 0.45)
	var tip := start + forward * length
	var neck := tip - forward * length * 0.40
	var shaft_width := 0.065
	var head_width := 0.20
	var arrow := ImmediateMesh.new()
	arrow.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _arrow_material)
	_triangle(arrow, start - side * shaft_width, start + side * shaft_width, neck + side * shaft_width)
	_triangle(arrow, start - side * shaft_width, neck + side * shaft_width, neck - side * shaft_width)
	_triangle(arrow, neck - side * head_width, neck + side * head_width, tip)
	arrow.surface_end()
	_add_mesh("Seta_" + direction, arrow)


func _room_center(room: Room) -> Vector3:
	if is_instance_valid(room.combat_area):
		for child in room.combat_area.get_children():
			if child is CollisionShape3D:
				return room.to_local(child.global_position)
	return Vector3.ZERO


func _project_size(basis: Basis, size: Vector3, axis: Vector3) -> float:
	return (
		absf(basis.x.dot(axis)) * size.x
		+ absf(basis.y.dot(axis)) * size.y
		+ absf(basis.z.dot(axis)) * size.z
	)


func _glow_vertex(mesh: ImmediateMesh, point: Vector3, uv: Vector2) -> void:
	mesh.surface_set_uv(uv)
	mesh.surface_add_vertex(point)


func _triangle(mesh: ImmediateMesh, a: Vector3, b: Vector3, c: Vector3) -> void:
	mesh.surface_add_vertex(a)
	mesh.surface_add_vertex(b)
	mesh.surface_add_vertex(c)


func _add_mesh(mesh_name: String, mesh: ImmediateMesh) -> void:
	var indicator := MeshInstance3D.new()
	indicator.name = mesh_name
	indicator.mesh = mesh
	indicator.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	indicator.add_to_group(&"footprint_ignore")
	add_child(indicator)
