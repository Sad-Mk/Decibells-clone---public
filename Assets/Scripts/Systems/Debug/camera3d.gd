extends Camera3D


# ============================================================
# MOVIMENTO
# ============================================================

@export_category("Movimento")

@export var move_speed: float = 50.0
@export var fast_speed: float = 300.0
@export var slow_speed: float = 15.0

@export var acceleration: float = 8.0
@export var deceleration: float = 12.0


# ============================================================
# ROTAÇÃO
# ============================================================

@export_category("Rotação")

@export var mouse_sensitivity: float = 0.003
@export var rotation_smoothness: float = 12.0

@export var min_pitch: float = -85.0
@export var max_pitch: float = 85.0


# ============================================================
# PAN
# ============================================================

@export_category("Pan")

@export var pan_sensitivity: float = 0.8
@export var pan_smoothness: float = 12.0


# ============================================================
# ZOOM
# ============================================================

@export_category("Zoom")

@export var zoom_speed: float = 500.0
@export var zoom_smoothness: float = 10.0

@export var min_height: float = 5.0
@export var max_height: float = 2000.0


# ============================================================
# INICIALIZAÇÃO
# ============================================================

@export_category("Inicialização")

@export var height_above_map: float = 500.0


# ============================================================
# ESTADO
# ============================================================

var mouse_captured: bool = false
var panning: bool = false
var initialized: bool = false


# ============================================================
# MOVIMENTO INTERNO
# ============================================================

var current_velocity := Vector3.ZERO
var target_velocity := Vector3.ZERO


# ============================================================
# ROTAÇÃO INTERNA
# ============================================================

var target_yaw: float = 0.0
var target_pitch: float = -45.0


# ============================================================
# PAN
# ============================================================

var pan_velocity := Vector3.ZERO


# ============================================================
# ZOOM
# ============================================================

var zoom_velocity: float = 0.0


# ============================================================
# READY
# ============================================================

func _ready() -> void:

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	call_deferred("_position_above_map")


# ============================================================
# POSICIONA A CÂMERA ACIMA DO MAPA
# ============================================================

func _position_above_map() -> void:

	await get_tree().process_frame
	await get_tree().process_frame


	var world_generator := get_parent().get_node_or_null(
		"Word3Dmap"
	)


	if world_generator == null:

		push_error(
			"DebugCamera: WorldGenerator não encontrado."
		)

		return


	if world_generator.spawned_rooms.is_empty():

		push_error(
			"DebugCamera: nenhuma sala foi gerada."
		)

		return


	var min_x: float = INF
	var max_x: float = -INF

	var min_z: float = INF
	var max_z: float = -INF


	for room in world_generator.spawned_rooms:

		if room == null:
			continue


		var bounds: AABB = _get_room_bounds(room)


		if bounds.size == Vector3.ZERO:
			continue


		min_x = min(min_x, bounds.position.x)
		max_x = max(max_x, bounds.end.x)

		min_z = min(min_z, bounds.position.z)
		max_z = max(max_z, bounds.end.z)


	if min_x == INF or min_z == INF:

		push_error(
			"DebugCamera: não foi possível "
			+ "calcular os limites do mapa."
		)

		return


	var center_x: float = (
		min_x + max_x
	) * 0.5


	var center_z: float = (
		min_z + max_z
	) * 0.5


	var map_center := Vector3(
		center_x,
		0.0,
		center_z
	)


	global_position = (
		map_center
		+ Vector3(
			0.0,
			height_above_map,
			0.0
		)
	)


	# ========================================================
	# ROTAÇÃO INICIAL
	# ========================================================

	target_yaw = rotation.y
	target_pitch = -45.0


	rotation_degrees = Vector3(
		target_pitch,
		target_yaw,
		0.0
	)


	look_at(
		map_center,
		Vector3.UP
	)


	# Guarda a rotação produzida pelo look_at
	target_yaw = rotation.y
	target_pitch = rotation.x


	initialized = true


	print(
		"DebugCamera posicionada em: ",
		global_position
	)

	print(
		"Centro do mapa: ",
		map_center
	)


# ============================================================
# INPUT
# ============================================================

func _unhandled_input(event: InputEvent) -> void:

	# ========================================================
	# BOTÕES DO MOUSE
	# ========================================================

	if event is InputEventMouseButton:

		# ----------------------------------------------------
		# BOTÃO DIREITO
		# ----------------------------------------------------

		if event.button_index == MOUSE_BUTTON_RIGHT:

			mouse_captured = event.pressed

			if mouse_captured:

				Input.mouse_mode = (
					Input.MOUSE_MODE_CAPTURED
				)

			else:

				Input.mouse_mode = (
					Input.MOUSE_MODE_VISIBLE
				)


		# ----------------------------------------------------
		# BOTÃO DO MEIO
		# ----------------------------------------------------

		if event.button_index == MOUSE_BUTTON_MIDDLE:

			panning = event.pressed


		# ----------------------------------------------------
		# SCROLL
		# ----------------------------------------------------

		if event.button_index == MOUSE_BUTTON_WHEEL_UP:

			zoom_velocity -= zoom_speed


		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:

			zoom_velocity += zoom_speed


	# ========================================================
	# MOVIMENTO DO MOUSE
	# ========================================================

	if event is InputEventMouseMotion:

		if mouse_captured:

			_rotate_camera(event.relative)


		if panning:

			_pan_camera(event.relative)


	# ========================================================
	# ESC
	# ========================================================

	if event is InputEventKey:

		if event.keycode == KEY_ESCAPE and event.pressed:

			mouse_captured = false
			panning = false

			Input.mouse_mode = (
				Input.MOUSE_MODE_VISIBLE
			)


# ============================================================
# ROTAÇÃO
# ============================================================

func _rotate_camera(
	mouse_delta: Vector2
	) -> void:

	# Horizontal
	target_yaw -= (
		mouse_delta.x
		* mouse_sensitivity
	)


	# Vertical
	target_pitch -= (
		mouse_delta.y
		* mouse_sensitivity
	)


	# Limita a rotação vertical
	target_pitch = clamp(
		target_pitch,
		deg_to_rad(min_pitch),
		deg_to_rad(max_pitch)
	)


# ============================================================
# PAN
# ============================================================

func _pan_camera(
	mouse_delta: Vector2
	) -> void:

	var right := global_transform.basis.x
	var up := global_transform.basis.y


	var movement := (
		-right
		* mouse_delta.x
		* pan_sensitivity
	)


	movement += (
		up
		* mouse_delta.y
		* pan_sensitivity
	)


	pan_velocity += movement


# ============================================================
# MOVIMENTO WASD
# ============================================================

func _get_movement_direction() -> Vector3:

	var direction := Vector3.ZERO


	# --------------------------------------------------------
	# IMPORTANTE:
	# usa somente o Y da rotação.
	# A inclinação da câmera NÃO afeta o WASD.
	# --------------------------------------------------------

	var yaw_basis := Basis(
		Vector3.UP,
		target_yaw
	)


	var forward := -yaw_basis.z
	var right := yaw_basis.x


	# --------------------------------------------------------
	# W
	# --------------------------------------------------------

	if Input.is_key_pressed(KEY_W):

		direction += forward


	# --------------------------------------------------------
	# S
	# --------------------------------------------------------

	if Input.is_key_pressed(KEY_S):

		direction -= forward


	# --------------------------------------------------------
	# A
	# --------------------------------------------------------

	if Input.is_key_pressed(KEY_A):

		direction -= right


	# --------------------------------------------------------
	# D
	# --------------------------------------------------------

	if Input.is_key_pressed(KEY_D):

		direction += right


	# --------------------------------------------------------
	# SPACE
	# --------------------------------------------------------

	if Input.is_key_pressed(KEY_SPACE):

		direction += Vector3.UP


	# --------------------------------------------------------
	# CTRL
	# --------------------------------------------------------

	if Input.is_key_pressed(KEY_CTRL):

		direction -= Vector3.UP


	if direction.length_squared() > 0.0:

		direction = direction.normalized()


	return direction


# ============================================================
# ZOOM
# ============================================================

func _update_zoom(delta: float) -> void:

	if abs(zoom_velocity) < 0.01:

		return


	var forward := -global_transform.basis.z


	var movement := (
		forward
		* zoom_velocity
		* delta
	)


	global_position += movement


	# --------------------------------------------------------
	# Limita altura
	# --------------------------------------------------------

	global_position.y = clamp(
		global_position.y,
		min_height,
		max_height
	)


	zoom_velocity = move_toward(
		zoom_velocity,
		0.0,
		zoom_speed
		* zoom_smoothness
		* delta
	)


# ============================================================
# ATUALIZAÇÃO
# ============================================================

func _process(delta: float) -> void:

	if not initialized:

		return


	# ========================================================
	# ROTAÇÃO SUAVE
	# ========================================================

	rotation.y = lerp_angle(
		rotation.y,
		target_yaw,
		1.0 - exp(
			-rotation_smoothness
			* delta
		)
	)


	rotation.x = lerp(
		rotation.x,
		target_pitch,
		1.0 - exp(
			-rotation_smoothness
			* delta
		)
	)


	rotation.z = 0.0


	# ========================================================
	# DIREÇÃO
	# ========================================================

	var direction := _get_movement_direction()


	# ========================================================
	# VELOCIDADE
	# ========================================================

	var current_speed := move_speed


	if Input.is_key_pressed(KEY_SHIFT):

		current_speed = fast_speed


	elif Input.is_key_pressed(KEY_ALT):

		current_speed = slow_speed


	target_velocity = (
		direction
		* current_speed
	)


	# ========================================================
	# ACELERAÇÃO / DESACELERAÇÃO
	# ========================================================

	var acceleration_speed := acceleration


	if direction.length_squared() == 0.0:

		acceleration_speed = deceleration


	current_velocity = current_velocity.lerp(
		target_velocity,
		1.0 - exp(
			-acceleration_speed
			* delta
		)
	)


	global_position += (
		current_velocity
		* delta
	)


	# ========================================================
	# PAN SUAVE
	# ========================================================

	if pan_velocity.length_squared() > 0.001:

		global_position += (
			pan_velocity
			* delta
		)


		pan_velocity = pan_velocity.lerp(
			Vector3.ZERO,
			1.0 - exp(
				-12.0
				* delta
			)
		)


	# ========================================================
	# ZOOM
	# ========================================================

	_update_zoom(delta)


# ============================================================
# OBTÉM LIMITES DA SALA
# ============================================================

func _get_room_bounds(room: Node3D) -> AABB:

	var meshes := room.find_children(
		"*",
		"MeshInstance3D",
		true,
		false
	)


	var result := AABB()
	var found := false


	for mesh in meshes:

		if not mesh is MeshInstance3D:

			continue


		var mesh_instance := (
			mesh as MeshInstance3D
		)


		if mesh_instance.mesh == null:

			continue


		var local_aabb: AABB = (
			mesh_instance.get_aabb()
		)


		var corners := [
			local_aabb.position,
			local_aabb.position
				+ Vector3(local_aabb.size.x, 0, 0),
			local_aabb.position
				+ Vector3(0, local_aabb.size.y, 0),
			local_aabb.position
				+ Vector3(0, 0, local_aabb.size.z),
			local_aabb.position
				+ Vector3(local_aabb.size.x, local_aabb.size.y, 0),
			local_aabb.position
				+ Vector3(local_aabb.size.x, 0, local_aabb.size.z),
			local_aabb.position
				+ Vector3(0, local_aabb.size.y, local_aabb.size.z),
			local_aabb.end
		]


		for corner in corners:

			var world_point: Vector3 = (
				mesh_instance.global_transform
				* corner
			)


			if not found:

				result = AABB(
					world_point,
					Vector3.ZERO
				)

				found = true

			else:

				result = result.expand(
					world_point
				)


	if not found:

		return AABB()


	return result
