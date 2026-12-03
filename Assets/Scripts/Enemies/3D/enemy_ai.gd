class_name EnemyAI
extends Node

#==================================================
# ESTADOS
#==================================================

enum State {
	IDLE,
	WANDER,
	CHASE,
	CIRCLE,
	RETREAT,
	ATTACK
}

enum AttackPattern {
	CIRCLE_ATTACK,
	CHASE_ATTACK
}

var state: State = State.WANDER

#==================================================
# REFERÊNCIAS
#==================================================

@onready var enemy: CharacterBody3D = get_parent()
@onready var navigation_agent: NavigationAgent3D = $"../NavigationAgent3D"

# ==================================================
# OTIMIZAÇÃO DA NAVEGAÇÃO
# ==================================================

@export_category("Navigation Optimization")

# Intervalo mínimo entre verificações de atualização do caminho.
@export_range(0.05, 0.5, 0.01)
var intervalo_recalculo_navegacao: float = 0.10

# Distância mínima que o destino precisa mudar para solicitar outro caminho.
@export_range(0.05, 1.0, 0.05)
var distancia_recalculo_navegacao: float = 0.25

var _tempo_recalculo_navegacao: float = 0.0
var _ultimo_destino_navegacao: Vector3 = Vector3.ZERO
var _ultimo_modo_navegacao: int = -1
var _tem_destino_navegacao: bool = false




#==================================================
# KNOCKBACK
#==================================================

@export_category("Knockback")

@export_range(1.0, 100.0, 1.0)
var knockback_desaceleracao: float = 24.0

var knockback_velocity: Vector3 = Vector3.ZERO

#==================================================
# WANDER
#==================================================

@export_category("Wander")
@export var wander_radius: float = 10.0
@export var wander_wait_time: float = 2.0
@export var wander_arrival_distance: float = 0.8

var wander_target := Vector3.ZERO
var wander_wait := 0.0
var has_wander_target := false

@export var wander_target_spacing: float = 1.5
@export var wander_stuck_timeout: float = 1.5
@export var wander_max_travel_time: float = 12.0

var _wander_stuck_elapsed: float = 0.0
var _wander_travel_elapsed: float = 0.0
var _wander_progress_position: Vector3 = Vector3.ZERO

#==================================================
# ALVO
#==================================================

var target: CharacterBody3D = null
var current_room: Room = null

func focar_vitrola(vitrola: CharacterBody3D) -> bool:
	if not is_instance_valid(vitrola) or vitrola.get("morto") == true:
		return false
	if enemy.is_in_group("chefes") or enemy.is_in_group("mini_chefes") or enemy.get("morto") == true:
		return false
	if state not in [State.WANDER, State.IDLE] or enemy.get("atacando") == true:
		return false
	var outro: Node = enemy.get("player") as Node
	if is_instance_valid(target) or is_instance_valid(outro):
		return false
	if enemy.has_method("_definir_player"):
		enemy.call("_definir_player", vitrola)
	else:
		enemy.set("player", vitrola)
	set_target(vitrola)
	return true


func largar_vitrola(vitrola: CharacterBody3D) -> void:
	if target != vitrola and enemy.get("player") != vitrola:
		return
	if enemy.has_method("vitrola_voltar_a_vagar"):
		enemy.call("vitrola_voltar_a_vagar")
	else:
		enemy.set("player", null)
	target = null
	state = State.WANDER
	has_wander_target = false
	_tem_destino_navegacao = false
	_ultimo_modo_navegacao = -1
	_reset_circle_progress()
	_stop_movement()

func setup_room(room: Room) -> void:
	current_room = room

func notify_room_defeated() -> void:
	if not is_instance_valid(current_room):
		return

	current_room.enemy_defeated()
	current_room = null
	
func _physics_process(delta: float) -> void:
	
	# Controla a frequência de atualização da navegação.
	_tempo_recalculo_navegacao = maxf(
		0.0,
		_tempo_recalculo_navegacao - delta
	)

	# --------------------------------------------------
	# PRIORIDADE: KNOCKBACK
	# --------------------------------------------------

	if knockback_velocity.length_squared() > 0.01:
		enemy.velocity.x = knockback_velocity.x
		enemy.velocity.z = knockback_velocity.z

		# Desacelera gradualmente o empurrão.
		knockback_velocity = knockback_velocity.move_toward(
			Vector3.ZERO,
			knockback_desaceleracao * delta
		)

		# Impede a IA de sobrescrever o movimento neste quadro.
		return

	# --------------------------------------------------
	# COMPORTAMENTO ORIGINAL DA IA
	# --------------------------------------------------

	if enemy.get("atacando") == true:
		_stop_movement()
		return

	match state:
		State.WANDER:
			_process_wander(delta)

		State.CHASE:
			_process_chase(delta)

		State.CIRCLE:
			_process_circle(delta)

		State.ATTACK:
			_process_attack(delta)

		State.RETREAT:
			_process_retreat(delta)

func _process_wander(delta: float) -> void:
	if not has_wander_target:
		_stop_movement()
		wander_wait -= delta
		if wander_wait <= 0.0:
			_choose_wander_target()
		return

	# Ao voltar do combate, descarta um caminho que foi usado para perseguir.
	if navigation_agent.target_position.distance_squared_to(wander_target) > 0.01:
		_wander_finish(randf_range(0.15, 0.45))
		return

	var arrival: float = maxf(0.1, wander_arrival_distance)
	if (
		_wander_distance_squared(enemy.global_position, wander_target) <= arrival * arrival
		or navigation_agent.is_navigation_finished()
	):
		_wander_finish(randf_range(wander_wait_time * 0.6, wander_wait_time * 1.4))
		return

	_wander_travel_elapsed += delta
	if _wander_travel_elapsed >= maxf(0.5, wander_max_travel_time):
		_wander_finish(randf_range(0.15, 0.45))
		return

	# Mede deslocamento real: velocity pode continuar alta contra uma parede.
	if _wander_distance_squared(enemy.global_position, _wander_progress_position) >= 0.0225:
		_wander_progress_position = enemy.global_position
		_wander_stuck_elapsed = 0.0
	else:
		_wander_stuck_elapsed += delta

	if _wander_stuck_elapsed >= maxf(0.2, wander_stuck_timeout):
		_wander_finish(randf_range(0.15, 0.45))
		return

	var next_position: Vector3 = navigation_agent.get_next_path_position()
	var direction: Vector3 = next_position - enemy.global_position
	direction.y = 0.0
	var distance: float = direction.length()
	if distance <= 0.001:
		_stop_movement()
		return

	# Evita passar pelo proximo ponto e ficar oscilando ao redor dele.
	var move_speed: float = minf(maxf(enemy.speed, 0.0), distance / maxf(delta, 0.001))
	direction /= distance
	enemy.velocity.x = direction.x * move_speed
	enemy.velocity.z = direction.z * move_speed


func _wander_navigation_region(navigation_map: RID) -> RID:
	if is_instance_valid(current_room):
		var room_region: NavigationRegion3D = current_room.get_node_or_null(
			"NavigationRegion3D"
		) as NavigationRegion3D
		if is_instance_valid(room_region):
			if room_region.navigation_mesh == null:
				return RID()
			if room_region.navigation_mesh.get_polygon_count() == 0:
				return RID()
			if room_region.get_navigation_map() != navigation_map:
				return RID()
			return room_region.get_rid()

	# Permite testar um inimigo isolado, sem uma sala associada.
	return NavigationServer3D.map_get_closest_point_owner(navigation_map, enemy.global_position)

func _choose_wander_target() -> void:
	_stop_movement()
	has_wander_target = false
	# Se nao houver destino disponivel, tenta novamente apos uma pequena pausa.
	wander_wait = randf_range(0.25, 0.6)
	if not is_in_group("enemy_ai_wander"):
		add_to_group("enemy_ai_wander")

	var navigation_map: RID = navigation_agent.get_navigation_map()
	if not navigation_map.is_valid():
		return
	if NavigationServer3D.map_get_iteration_id(navigation_map) == 0:
		return

	var region: RID = _wander_navigation_region(navigation_map)
	if not region.is_valid():
		return
	if not NavigationServer3D.region_get_enabled(region):
		return
	if NavigationServer3D.region_get_iteration_id(region) == 0:
		return
	if (NavigationServer3D.region_get_navigation_layers(region) & navigation_agent.navigation_layers) == 0:
		return

	var min_distance: float = maxf(0.5, wander_arrival_distance + 0.3)
	var max_distance: float = maxf(wander_radius, min_distance)
	for _attempt in range(24):
		# Sorteia diretamente na malha da sala, sem empurrar pontos para cantos.
		var candidate: Vector3 = NavigationServer3D.region_get_random_point(
			region, navigation_agent.navigation_layers, true
		)
		var distance_squared: float = _wander_distance_squared(enemy.global_position, candidate)
		if distance_squared < min_distance * min_distance:
			continue
		if distance_squared > max_distance * max_distance:
			continue
		if _wander_destination_is_occupied(candidate):
			continue

		# Um ponto pode estar na malha e pertencer a uma parte desconectada dela.
		var path: PackedVector3Array = NavigationServer3D.map_get_path(
			navigation_map, enemy.global_position, candidate, true,
			navigation_agent.navigation_layers
		)
		if path.is_empty():
			continue
		if path[path.size() - 1].distance_squared_to(candidate) > 0.04:
			continue

		wander_target = candidate
		navigation_agent.target_position = candidate
		has_wander_target = true
		_wander_progress_position = enemy.global_position
		_wander_stuck_elapsed = 0.0
		_wander_travel_elapsed = 0.0
		return

func _wander_destination_is_occupied(position: Vector3) -> bool:
	var spacing: float = maxf(0.0, wander_target_spacing)
	for node in get_tree().get_nodes_in_group("enemy_ai_wander"):
		var other: EnemyAI = node as EnemyAI
		if other == null or other == self:
			continue
		if not is_instance_valid(other.enemy) or other.enemy.is_queued_for_deletion():
			continue
		if other.enemy.get("morto") == true:
			continue
		if is_instance_valid(current_room) and other.current_room != current_room:
			continue
		if _wander_distance_squared(position, other.enemy.global_position) < spacing * spacing:
			return true
		if other.state == State.WANDER and other.has_wander_target:
			if _wander_distance_squared(position, other.wander_target) < spacing * spacing:
				return true
	return false

func _wander_finish(wait_time: float) -> void:
	has_wander_target = false
	wander_wait = maxf(0.0, wait_time)
	_wander_stuck_elapsed = 0.0
	_wander_travel_elapsed = 0.0
	_stop_movement()

func _wander_distance_squared(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_squared_to(Vector2(b.x, b.z))

#==================================================
# DETECÇÃO
#==================================================

func set_target(new_target: CharacterBody3D) -> void:
	if not is_instance_valid(new_target):
		return

	# O Fantasma pode receber dano enquanto contorna o mesmo jogador.
	# Nesse caso, conservar o estado evita reiniciar a volta a cada golpe.
	if circle_requires_orbit and new_target == target and state != State.WANDER:
		return
		
	var alvo_mudou: bool = target != new_target
	
	target = new_target
	
	if alvo_mudou:
		_ultimo_modo_navegacao = -1
		_tem_destino_navegacao = false
		_tempo_recalculo_navegacao = 0.0
	
	if circle_requires_orbit:
		_reset_circle_progress()
	state = State.CHASE
	
#==================================================
# CHASE
#==================================================

func _deve_recalcular_destino_navegacao(
	destino: Vector3,
	modo: int
	) -> bool:

	var intervalo := maxf(0.05, intervalo_recalculo_navegacao)
	var distancia := maxf(0.05, distancia_recalculo_navegacao)

	# Quando muda o tipo de movimento, atualiza imediatamente.
	if modo != _ultimo_modo_navegacao:
		_ultimo_modo_navegacao = modo
		_ultimo_destino_navegacao = destino
		_tem_destino_navegacao = true
		_tempo_recalculo_navegacao = intervalo
		return true

	# Ainda não chegou o momento de verificar novamente.
	if _tempo_recalculo_navegacao > 0.0:
		return false

	# Reinicia o intervalo.
	_tempo_recalculo_navegacao = intervalo

	# O destino praticamente não mudou.
	if (
		_tem_destino_navegacao
		and _ultimo_destino_navegacao.distance_squared_to(destino)
		< distancia * distancia
	):
		return false

	# Registra o novo destino.
	_ultimo_destino_navegacao = destino
	_tem_destino_navegacao = true

	return true

func _process_chase(_delta: float) -> void:
	if not is_instance_valid(target):
		target = null
		state = State.WANDER
		return

	var distance_to_target := enemy.global_position.distance_to(
		target.global_position
	)

	# Este comportamento é opcional; os outros inimigos mantêm o fluxo antigo.
	if circle_requires_orbit and attack_pattern == AttackPattern.CIRCLE_ATTACK:
		if distance_to_target <= circle_start_distance + circle_extra_distance:
			_stop_movement()
			_reset_circle_progress()
			state = State.CIRCLE
			return

	# Chegou na distância de combate
	if distance_to_target <= attack_distance:
		_stop_movement()

		match attack_pattern:
			AttackPattern.CIRCLE_ATTACK:
				if circle_requires_orbit:
					_reset_circle_progress()
				state = State.CIRCLE

			AttackPattern.CHASE_ATTACK:
				state = State.ATTACK

		return

	# Atualiza o destino somente quando necessário.
	var destino := target.global_position

	if _deve_recalcular_destino_navegacao(
		destino,
		State.CHASE
	):
		navigation_agent.target_position = destino

	if navigation_agent.is_navigation_finished():
		_stop_movement()
		return

	var next_position := navigation_agent.get_next_path_position()

	var direction := next_position - enemy.global_position
	direction.y = 0.0

	if direction.length_squared() <= 0.001:
		_stop_movement()
		return

	direction = direction.normalized()

	enemy.velocity.x = direction.x * enemy.speed
	enemy.velocity.z = direction.z * enemy.speed
	
func aplicar_knockback(direcao: Vector3, forca: float) -> void:
	if not is_instance_valid(enemy):
		return

	if forca <= 0.0:
		return

	# O empurrão acontece no plano horizontal.
	direcao.y = 0.0

	if direcao.length_squared() <= 0.001:
		return

	knockback_velocity = direcao.normalized() * forca
	
func _stop_movement() -> void:
	enemy.velocity.x = 0.0
	enemy.velocity.z = 0.0
	
func _move_to_position(position: Vector3, move_speed: float) -> void:
	if _deve_recalcular_destino_navegacao(
		position,
		State.ATTACK
	):
		navigation_agent.target_position = position


	if navigation_agent.is_navigation_finished():
		_stop_movement()
		return

	var next_position := navigation_agent.get_next_path_position()

	var direction := next_position - enemy.global_position
	direction.y = 0.0

	if direction.length_squared() <= 0.001:
		_stop_movement()
		return

	direction = direction.normalized()

	enemy.velocity.x = direction.x * move_speed
	enemy.velocity.z = direction.z * move_speed

#==================================================
# CIRCLE
#==================================================

@export_category("Circle")
@export var circle_distance: float = 0.5
@export var circle_start_distance: float = 1.0
@export var circle_speed: float = 5.0
@export var circle_direction: int = 1
@export var circle_recalculate_distance: float = 0.5

# Ative apenas na instância do Fantasma. O Carcere preserva o comportamento atual.
@export var circle_requires_orbit: bool = false
@export_range(0.0, 10.0, 0.1) var circle_extra_distance: float = 0.8
@export_range(0.0, 360.0, 5.0) var circle_min_angle_degrees: float = 180.0
@export_range(0.0, 1.0, 0.05) var circle_attack_chance: float = 0.8
@export_range(15.0, 360.0, 5.0) var circle_retry_angle_degrees: float = 90.0
@export var attack_from_orbit: bool = false
@export var circle_direct_movement: bool = false
@export_range(1, 32, 1) var circle_floor_layer: int = 2

var last_circle_position := Vector3.ZERO
var has_circle_target := false
var circle_angle_progress := 0.0
var circle_next_attack_angle := 0.0
var circle_last_angle := 0.0
var circle_last_enemy_position := Vector3.ZERO
var circle_angle_initialized := false

func _reset_circle_progress() -> void:
	circle_angle_progress = 0.0
	circle_next_attack_angle = deg_to_rad(circle_min_angle_degrees)
	circle_angle_initialized = false
	has_circle_target = false

func _update_circle_progress() -> void:
	var offset := Vector2(
		enemy.global_position.x - target.global_position.x,
		enemy.global_position.z - target.global_position.z
	)
	if offset.length_squared() <= 0.001:
		circle_angle_initialized = false
		return

	var current_angle := offset.angle()
	if not circle_angle_initialized:
		circle_last_angle = current_angle
		circle_last_enemy_position = enemy.global_position
		circle_angle_initialized = true
		return

	var step := wrapf(current_angle - circle_last_angle, -PI, PI)
	circle_last_angle = current_angle
	var movement := Vector2(
		enemy.global_position.x - circle_last_enemy_position.x,
		enemy.global_position.z - circle_last_enemy_position.z
	)
	circle_last_enemy_position = enemy.global_position
	if movement.length_squared() <= 0.0001:
		return

	# Só conta a volta efetivamente percorrida na direção escolhida.
	var forward_step := step * (1.0 if circle_direction >= 0 else -1.0)
	if absf(forward_step) <= deg_to_rad(45.0):
		circle_angle_progress = maxf(0.0, circle_angle_progress + forward_step)

func _try_circle_attack() -> bool:
	if not enemy.pode_atacar or circle_angle_progress < circle_next_attack_angle:
		return false

	if randf() < circle_attack_chance:
		_reset_circle_progress()
		_stop_movement()
		state = State.ATTACK
		return true

	# Falhou no sorteio: segue contornando até completar mais um trecho.
	circle_next_attack_angle = circle_angle_progress + deg_to_rad(circle_retry_angle_degrees)
	return false

func _process_circle(delta: float) -> void:
	if circle_requires_orbit:
		_process_circle_orbit(delta)
	else:
		_process_circle_legacy(delta)

# Mantém a lógica original para os inimigos que não ativarem o contorno novo.
func _process_circle_legacy(_delta: float) -> void:
	if not is_instance_valid(target):
		target = null
		state = State.WANDER
		return
		
	var distance_to_target := enemy.global_position.distance_to(
		target.global_position
	)
	
	if distance_to_target <= retreat_trigger_distance:
		if retreat_after_attack:
			state = State.RETREAT
			return

	if distance_to_target > circle_start_distance + 2.0:
		circle_timer = 0.0
		state = State.CHASE
		return

	var direction_to_enemy := enemy.global_position - target.global_position
	direction_to_enemy.y = 0.0

	if direction_to_enemy.length_squared() <= 0.001:
		return

	direction_to_enemy = direction_to_enemy.normalized()

	# Direção perpendicular ao Player
	var tangent := Vector3(
		-direction_to_enemy.z,
		0.0,
		direction_to_enemy.x
	)

	tangent *= circle_direction

	# Posição desejada ao redor do Player
	var desired_position := (
		target.global_position
		+ direction_to_enemy * circle_distance
		+ tangent * 2.0
	)

	# Garante que o destino esteja na NavigationMesh
	var navigation_map := navigation_agent.get_navigation_map()

	var safe_position := NavigationServer3D.map_get_closest_point(
		navigation_map,
		desired_position
	)

	# Evita recalcular o caminho sem necessidade
	if last_circle_position.distance_to(safe_position) > circle_recalculate_distance:
		last_circle_position = safe_position
		navigation_agent.target_position = safe_position

	if navigation_agent.is_navigation_finished():
		enemy.velocity.x = 0.0
		enemy.velocity.z = 0.0
		return

	var next_position := navigation_agent.get_next_path_position()

	var direction := next_position - enemy.global_position
	direction.y = 0.0

	if direction.length_squared() <= 0.001:
		return

	direction = direction.normalized()

	enemy.velocity.x = direction.x * circle_speed
	enemy.velocity.z = direction.z * circle_speed
	
	circle_timer += _delta

	if circle_timer >= circle_before_attack:
		circle_timer = 0.0

		match attack_pattern:
			AttackPattern.CIRCLE_ATTACK:
				state = State.ATTACK

			AttackPattern.CHASE_ATTACK:
				state = State.ATTACK

func _process_circle_orbit(_delta: float) -> void:
	if not is_instance_valid(target):
		target = null
		_reset_circle_progress()
		state = State.WANDER
		return
		
	var distance_to_target := enemy.global_position.distance_to(
		target.global_position
	)
	
	if distance_to_target <= retreat_trigger_distance:
		if retreat_after_attack:
			_reset_circle_progress()
			state = State.RETREAT
			return

	if distance_to_target > circle_start_distance + circle_extra_distance + 2.0:
		circle_timer = 0.0
		_reset_circle_progress()
		state = State.CHASE
		return

	_update_circle_progress()
	if _try_circle_attack():
		return

	var direction_to_enemy := enemy.global_position - target.global_position
	direction_to_enemy.y = 0.0

	if direction_to_enemy.length_squared() <= 0.001:
		# Se os dois ocuparem o mesmo ponto, escolhe um lado para iniciar a volta.
		direction_to_enemy = Vector3.RIGHT

	direction_to_enemy = direction_to_enemy.normalized()

	# Direção perpendicular ao Player
	var tangent := Vector3(
		-direction_to_enemy.z,
		0.0,
		direction_to_enemy.x
	)

	tangent *= circle_direction

	# Opcional para o Fantasma: continua a volta mesmo quando o caminho da
	# NavigationMesh termina perto de uma parede ou do limite da sala.
	if circle_direct_movement:
		_move_circle_direct(direction_to_enemy, tangent, _delta)
		return

	# Posição desejada ao redor do Player
	var desired_position := (
		target.global_position
		+ direction_to_enemy * (circle_distance + circle_extra_distance)
		+ tangent * 2.0
	)

	# Garante que o destino esteja na NavigationMesh
	var navigation_map := navigation_agent.get_navigation_map()
	if not navigation_map.is_valid():
		_stop_movement()
		return

	var safe_position := NavigationServer3D.map_get_closest_point(
		navigation_map,
		desired_position
	)

	# Evita recalcular o caminho sem necessidade
	if not has_circle_target or last_circle_position.distance_to(safe_position) > circle_recalculate_distance:
		last_circle_position = safe_position
		has_circle_target = true
		navigation_agent.target_position = safe_position

	if navigation_agent.is_navigation_finished():
		_stop_movement()
		return

	var next_position := navigation_agent.get_next_path_position()

	var direction := next_position - enemy.global_position
	direction.y = 0.0

	if direction.length_squared() <= 0.001:
		_stop_movement()
		return

	direction = direction.normalized()

	enemy.velocity.x = direction.x * circle_speed
	enemy.velocity.z = direction.z * circle_speed
	
# Contorno livre: corrige o raio quando possível, mas nunca espera alcançar
# o raio ideal para avançar tangencialmente ao redor do jogador.
func _move_circle_direct(radial: Vector3, tangent: Vector3, delta: float) -> void:
	var offset := enemy.global_position - target.global_position
	offset.y = 0.0
	var raio_atual: float = offset.length()
	var raio_desejado: float = circle_distance + circle_extra_distance
	var correcao: float = clampf(
		(raio_desejado - raio_atual) / maxf(raio_desejado, 0.1),
		-0.8,
		0.8
	)
	var preferida: Vector3 = (tangent + radial * correcao).normalized()
	var candidatos: Array[Vector3] = [
		preferida,
		tangent,
		(tangent - radial * 0.8).normalized(),
		-radial
	]
	var distancia_previsao: float = maxf(0.2, circle_speed * maxf(delta, 0.016) * 2.0)
	for direcao in candidatos:
		var posicao_futura: Vector3 = enemy.global_position + direcao * distancia_previsao
		if _tem_chao_em(posicao_futura):
			enemy.velocity.x = direcao.x * circle_speed
			enemy.velocity.z = direcao.z * circle_speed
			return
	_stop_movement()

func _tem_chao_em(posicao: Vector3) -> bool:
	var camada: int = 1 << (circle_floor_layer - 1)
	# O ponto de origem do CharacterBody pode estar bem acima dos pés.
	# Usa a altura do contato real com o chão quando ela estiver disponível.
	var altura_chao: float = enemy.global_position.y
	var encontrou_contato := false
	if enemy.is_on_floor():
		for indice in range(enemy.get_slide_collision_count()):
			var colisao: KinematicCollision3D = enemy.get_slide_collision(indice)
			var corpo := colisao.get_collider() as CollisionObject3D
			if corpo != null and colisao.get_normal().dot(Vector3.UP) > 0.5:
				if (corpo.collision_layer & camada) != 0:
					altura_chao = colisao.get_position().y
					encontrou_contato = true
					break
	var altura_inicial: float = altura_chao + (2.0 if encontrou_contato else 10.0)
	var altura_final: float = altura_chao - (2.0 if encontrou_contato else 20.0)
	var ray := PhysicsRayQueryParameters3D.create(
		Vector3(posicao.x, altura_inicial, posicao.z),
		Vector3(posicao.x, altura_final, posicao.z),
		camada
	)
	var resultado: Dictionary = enemy.get_world_3d().direct_space_state.intersect_ray(ray)
	if resultado.is_empty():
		return false
	var normal: Vector3 = resultado["normal"]
	return normal.dot(Vector3.UP) > 0.5
	
#==================================================
# RETREAT
#==================================================

@export_category("Retreat")
@export var retreat_distance: float = 2.0
@export var retreat_speed: float = 2.0
@export var retreat_trigger_distance: float = 0.8

func _process_retreat(_delta: float) -> void:
	if not is_instance_valid(target):
		target = null
		state = State.WANDER
		return

	var distance_to_target := enemy.global_position.distance_to(
		target.global_position
	)

	# Já recuou o suficiente
	if distance_to_target >= retreat_distance:
		_stop_movement()

		match attack_pattern:
			AttackPattern.CIRCLE_ATTACK:
				if circle_requires_orbit:
					_reset_circle_progress()
				state = State.CIRCLE

			AttackPattern.CHASE_ATTACK:
				state = State.CHASE

		return

	# Direção contrária ao Player
	var away_direction := enemy.global_position - target.global_position
	away_direction.y = 0.0

	if away_direction.length_squared() <= 0.001:
		_stop_movement()
		return

	away_direction = away_direction.normalized()

	# Ponto para onde queremos recuar
	var desired_position := (
		enemy.global_position
		+ away_direction * retreat_distance
	)

	# Só procura uma nova posição na NavigationMesh quando necessário.
	if _deve_recalcular_destino_navegacao(
		desired_position,
		State.RETREAT
	):
		var navigation_map := navigation_agent.get_navigation_map()

		var safe_position := NavigationServer3D.map_get_closest_point(
			navigation_map,
			desired_position
		)

		navigation_agent.target_position = safe_position

	if navigation_agent.is_navigation_finished():
		_stop_movement()
		return

	var next_position := navigation_agent.get_next_path_position()

	var direction := next_position - enemy.global_position
	direction.y = 0.0

	if direction.length_squared() <= 0.001:
		_stop_movement()
		return

	direction = direction.normalized()

	enemy.velocity.x = direction.x * retreat_speed
	enemy.velocity.z = direction.z * retreat_speed

#==================================================
# COMBATE
#==================================================

@export_category("Combat")
@export var attack_pattern: AttackPattern = AttackPattern.CIRCLE_ATTACK
@export var circle_before_attack: float = 2.0
@export var attack_distance: float = 2.0
@export var retreat_after_attack: bool = false
var circle_timer: float = 0.0

func _process_attack(_delta: float) -> void:
	if not is_instance_valid(target):
		target = null
		state = State.WANDER
		return

	# Opcional: permanece perto para repetir o golpe ou persegue se o alvo fugir.
	# Enquanto a animacao toca, _physics_process() ja pausa esta funcao.
	if not retreat_after_attack:
		# So ativar apos o inimigo ter um avanco fisico na animacao de ataque.
		if circle_requires_orbit and attack_from_orbit:
			_stop_movement()
			if enemy.pode_atacar:
				enemy.atacar()
				_reset_circle_progress()
			state = State.CIRCLE
			return

		var distance_without_retreat := enemy.global_position.distance_to(
			target.global_position
		)
		if distance_without_retreat > attack_distance:
			if enemy.pode_atacar:
				# Ja decidiu atacar: aproxima-se ate alcancar o jogador.
				_move_to_position(target.global_position, enemy.speed)
			else:
				# Depois do golpe, volta a perseguir se o jogador fugiu.
				_stop_movement()
				state = State.CHASE
			return

		_stop_movement()
		if enemy.pode_atacar:
			enemy.atacar()
			if circle_requires_orbit:
				_reset_circle_progress()
				state = State.CIRCLE
		return

	# Se o ataque ainda estiver em recarga, continua contornando.
	if circle_requires_orbit and not enemy.pode_atacar:
		state = State.CIRCLE
		return

	var distance := enemy.global_position.distance_to(
		target.global_position
	)

	# Ainda está longe para atacar:
	# avança até o Player
	if distance > attack_distance:
		_move_to_position(target.global_position, enemy.speed)
		return

	_stop_movement()

	# Executa o ataque do próprio inimigo
	if enemy.pode_atacar:
		enemy.atacar()
		state = State.RETREAT
