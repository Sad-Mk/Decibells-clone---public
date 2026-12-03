extends CharacterBody3D

const IMPACTO_VISUAL = preload("res://Assets/Scripts/Enemies/3D/enemy_hit_feedback.gd")

# Eventos de audio; o AudioManager decide a frequencia das vozes de idle.
signal entrou_idle
signal preparacao_ataque_iniciada
signal preparacao_ataque_encerrada

var _audio_em_idle: bool = false

#==================================================
# CONFIGURAÇÕES
#==================================================

var speed: float = 0.0
var distancia_ataque: float = Global.save_data["enemies"]["fantasma"]["distanciaAtaque"]
var vida_max: float = Global.save_data["enemies"]["fantasma"]["vida"]["max"]

#==================================================
# VISUAL
#==================================================

@export_category("Visual")
@export var velocidade_rotacao: float = 360.0
@export var distancia_minima_rotacao: float = 0.1

@export_category("Ataque")
@export_range(0.0, 3.0, 0.01) var inicio_golpe: float = 0.80
@export_range(0.0, 3.0, 0.01) var fim_golpe: float = 1.30
@export_range(0.1, 10.0, 0.1) var velocidade_animacao_ataque: float = 1.0
@export_range(0.0, 3.0, 0.01) var inicio_avanco: float = 0.80
@export_range(0.0, 3.0, 0.01) var fim_avanco: float = 1.60
@export_range(0.0, 5.0, 0.1) var alcance_extra_avanco: float = 0.60
@export_range(0.0, 3.0, 0.1) var margem_acerto: float = 0.20
@export_range(0.0, 2.0, 0.05) var margem_borda_avanco: float = 0.50

@export_category("Contorno")
@export_range(0.0, 10.0, 0.1) var distancia_extra_contorno: float = 1.20
@export_range(0.0, 360.0, 5.0) var angulo_minimo_contorno: float = 180.0
@export_range(0.0, 1.0, 0.05) var chance_ataque_contorno: float = 0.80
@export_range(1, 32, 1) var camada_chao_contorno: int = 2
@export_range(1, 32, 1) var camada_obstaculos: int = 1
@export_range(0.2, 2.0, 0.05) var distancia_antecipacao_contorno: float = 0.65
@export_range(0.0, 2.0, 0.05) var intervalo_inversao_contorno: float = 0.40

#==================================================
# ESTADO
#==================================================

var vida: float
var morto := false
var pode_atacar := true
var atacando := false
var golpe_acertou := false
var ultima_posicao_player := Vector3.ZERO
var player: CharacterBody3D = null
var avanco_iniciado := false
var direcao_avanco := Vector3.ZERO
var alcance_avanco := 0.0
var distancia_percorrida_avanco := 0.0
var velocidade_avanco := 0.0
var avanco_bloqueado := false
var tempo_ate_inversao_contorno := 0.0
var fase_contorno_ativa := false
var camada_original: int
var mascara_original: int
var aviso_camada_chao := false
# Consulta de colisão reutilizada durante o contorno.
var _consulta_obstaculo_contorno: PhysicsShapeQueryParameters3D
var _exclusoes_obstaculo_contorno: Array[RID] = []

#==================================================
# DADOS
#==================================================

var dano: float = Global.save_data["enemies"]["fantasma"]["dano"]
var velocidade_ataque: float = Global.save_data["enemies"]["fantasma"]["velocidadeAtaque"]
const aceleration := 20.0

#==================================================
# NÓS
#==================================================

@onready var hurtbox: Area3D = $Hurtbox
@onready var hitbox: Area3D = $Hitbox
@onready var detection_area: Area3D = $DetectionArea
@onready var colisao_corpo: CollisionShape3D = $CollisionShape3D
@onready var model: Node3D = $Model
@onready var animation_player: AnimationPlayer = $"Model/fantas ma/AnimationPlayer"
@onready var ray_cast_3d: RayCast3D = $RayCast3D
@onready var timer_attack: Timer = $TimerAttack
@onready var timer_invulnerability: Timer = $TimerInvulnerability
@onready var navigation_agent: NavigationAgent3D = $NavigationAgent3D
@onready var ai: EnemyAI = $EnemyAI

#==================================================
# READY
#==================================================

func _enter_tree() -> void:
	add_to_group(&"audio_fantasma")


func _ready() -> void:
	vida = vida_max
	speed = float(Global.save_data["enemies"]["fantasma"]["velocidadeMovimento"])
	camada_original = collision_layer
	mascara_original = collision_mask
	ai.attack_distance = distancia_ataque
	ai.attack_pattern = EnemyAI.AttackPattern.CIRCLE_ATTACK
	ai.retreat_after_attack = false
	ai.circle_requires_orbit = true
	ai.attack_from_orbit = true
	ai.circle_distance = maxf(distancia_ataque + 0.5, ai.retreat_trigger_distance + 0.5)
	ai.circle_start_distance = ai.circle_distance + 0.7
	ai.circle_extra_distance = distancia_extra_contorno
	ai.circle_min_angle_degrees = angulo_minimo_contorno
	ai.circle_attack_chance = chance_ataque_contorno
	ai.circle_direct_movement = true
	ai.circle_floor_layer = camada_chao_contorno

	# A velocidade 1x aqui evita multiplicar todas as animações.
	animation_player.speed_scale = 1.0
	if not animation_player.animation_finished.is_connected(_on_animation_finished):
		animation_player.animation_finished.connect(_on_animation_finished)

	timer_attack.one_shot = true
	if not timer_attack.timeout.is_connected(_on_timer_attack_timeout):
		timer_attack.timeout.connect(_on_timer_attack_timeout)

	hurtbox.add_to_group("hurtbox")
	hurtbox.set_meta("owner", self)
	hitbox.add_to_group("hitbox")
	hitbox.set_meta("owner", self)
	
	# Configura uma única consulta para reutilizar durante o contorno.
	_consulta_obstaculo_contorno = PhysicsShapeQueryParameters3D.new()
	_consulta_obstaculo_contorno.shape = colisao_corpo.shape
	_consulta_obstaculo_contorno.collision_mask = 1 << (camada_obstaculos - 1)
	_consulta_obstaculo_contorno.collide_with_areas = true

	_atualizar_exclusoes_obstaculo_contorno()


func _atualizar_exclusoes_obstaculo_contorno() -> void:
	if _consulta_obstaculo_contorno == null:
		return

	_exclusoes_obstaculo_contorno.clear()

	_exclusoes_obstaculo_contorno.append(get_rid())
	_exclusoes_obstaculo_contorno.append(hurtbox.get_rid())
	_exclusoes_obstaculo_contorno.append(hitbox.get_rid())
	_exclusoes_obstaculo_contorno.append(detection_area.get_rid())

	if is_instance_valid(player):
		_exclusoes_obstaculo_contorno.append(player.get_rid())

	_consulta_obstaculo_contorno.exclude = _exclusoes_obstaculo_contorno



#==================================================
# MOVIMENTO / JANELA DE DANO
#==================================================

func _physics_process(delta: float) -> void:
	if morto:
		return

	_atualizar_fase_contorno()
	_verificar_desvio_contorno(delta)

	var momento_ataque: float = 0.0
	if atacando:
		velocity.x = 0.0
		velocity.z = 0.0
		momento_ataque = animation_player.current_animation_position
		if momento_ataque >= inicio_avanco and momento_ataque < fim_avanco:
			if not avanco_iniciado:
				_iniciar_avanco()
			_aplicar_avanco(delta)

	# Captura a direção antes de a colisão modificar velocity.
	var direcao_visual := Vector3(velocity.x, 0.0, velocity.z)

	_aplicar_gravidade(delta)
	var posicao_anterior := global_position
	BocalOuro.mover(self)
	if atacando and avanco_iniciado:
		var deslocamento := global_position - posicao_anterior
		deslocamento.y = 0.0
		distancia_percorrida_avanco += deslocamento.length()

	if atacando and not golpe_acertou:
		if momento_ataque >= inicio_golpe and momento_ataque <= fim_golpe:
			_tentar_acertar_golpe()

	atualizar_visual(direcao_visual, delta)
	_atualizar_audio_idle()


func _atualizar_audio_idle() -> void:
	var esta_em_idle: bool = (
		not morto and not atacando and animation_player.current_animation == &"idle"
	)
	if esta_em_idle == _audio_em_idle:
		return
	_audio_em_idle = esta_em_idle
	if esta_em_idle:
		entrou_idle.emit()

# Durante o contorno e o ataque, o corpo atravessa paredes e inimigos.
# A camada do corpo fica vazia para que outras máscaras também não o bloqueiem.
# Hurtbox, Hitbox e DetectionArea são nós separados e mantêm suas camadas.
func _atualizar_fase_contorno() -> void:
	var deve_atravessar: bool = (
		ai.state == EnemyAI.State.CIRCLE
		or ai.state == EnemyAI.State.ATTACK and ai.attack_from_orbit
		or atacando
	)
	var camada_chao: int = 1 << (camada_chao_contorno - 1)
	if deve_atravessar and not fase_contorno_ativa:
		if not ai._tem_chao_em(global_position):
			if not aviso_camada_chao:
				push_warning("Fantasma: nenhum chão na camada de contorno foi encontrado sob o corpo.")
				aviso_camada_chao = true
			return
		collision_layer = 0
		collision_mask = camada_chao
		fase_contorno_ativa = true
	elif not deve_atravessar and fase_contorno_ativa and _pode_restaurar_colisao():
		collision_layer = camada_original
		collision_mask = mascara_original
		fase_contorno_ativa = false

# Se a perseguição recomeçar com o Fantasma dentro de uma parede ou de outro
# inimigo, espera sair desse corpo antes de restaurar a colisão normal.
func _pode_restaurar_colisao() -> bool:
	var camada_chao: int = 1 << (camada_chao_contorno - 1)
	var estado_fisico := get_world_3d().direct_space_state
	for dono in get_shape_owners():
		if is_shape_owner_disabled(dono):
			continue
		for indice in range(shape_owner_get_shape_count(dono)):
			var consulta := PhysicsShapeQueryParameters3D.new()
			consulta.shape = shape_owner_get_shape(dono, indice)
			consulta.transform = global_transform * shape_owner_get_transform(dono)
			consulta.collision_mask = mascara_original
			consulta.exclude = [get_rid()]
			for contato in estado_fisico.intersect_shape(consulta, 32):
				var corpo := contato["collider"] as CollisionObject3D
				if corpo == null or (corpo.collision_layer & camada_chao) == 0:
					return false
	return true

# O corpo continua atravessando obstáculos, mas consulta a própria forma de
# colisão antes de contorná-los. A IA compartilhada recebe apenas a inversão
# do sentido da volta; seus outros inimigos não executam esta consulta.
func _verificar_desvio_contorno(delta: float) -> void:
	tempo_ate_inversao_contorno = maxf(0.0, tempo_ate_inversao_contorno - delta)
	if atacando or ai.state != EnemyAI.State.CIRCLE:
		return

	var rumo := Vector3(velocity.x, 0.0, velocity.z)
	if rumo.length_squared() <= 0.0001:
		rumo = _tangente_contorno(ai.circle_direction)
	if rumo.length_squared() <= 0.0001:
		return
	if _trajeto_livre(rumo.normalized(), distancia_antecipacao_contorno):
		return

	# O sentido atual levaria a uma parede, porta, inimigo ou borda.
	velocity.x = 0.0
	velocity.z = 0.0
	if tempo_ate_inversao_contorno > 0.0:
		return
	var rumo_contrario := _tangente_contorno(-ai.circle_direction)
	if rumo_contrario.length_squared() <= 0.0001:
		return
	if not _trajeto_livre(rumo_contrario, distancia_antecipacao_contorno):
		return
	_inverter_sentido_contorno()
	velocity.x = rumo_contrario.x * ai.circle_speed
	velocity.z = rumo_contrario.z * ai.circle_speed

func _tangente_contorno(sentido: int) -> Vector3:
	if not is_instance_valid(ai.target):
		return Vector3.ZERO
	var radial: Vector3 = global_position - ai.target.global_position
	radial.y = 0.0
	if radial.length_squared() <= 0.0001:
		return Vector3.ZERO
	radial = radial.normalized()
	return Vector3(-radial.z, 0.0, radial.x) * (1.0 if sentido >= 0 else -1.0)

func _inverter_sentido_contorno() -> void:
	ai.circle_direction = -1 if ai.circle_direction >= 0 else 1
	# Mantém o trecho da volta já percorrido para não atrasar o próximo ataque.
	ai.circle_angle_initialized = false
	tempo_ate_inversao_contorno = intervalo_inversao_contorno

func _trajeto_livre(direcao: Vector3, distancia: float) -> bool:
	var amostras: int = int(ceil(distancia / 0.15))
	if amostras < 1:
		amostras = 1
	for indice in range(1, amostras + 1):
		var deslocamento: float = distancia * float(indice) / float(amostras)
		var posicao: Vector3 = global_position + direcao * deslocamento
		if not ai._tem_chao_em(posicao) or _tem_obstaculo_em(posicao):
			return false
	return true

func _tem_obstaculo_em(posicao: Vector3) -> bool:
	if (
		colisao_corpo.shape == null
		or _consulta_obstaculo_contorno == null
	):
		return false

	# Atualiza somente a posição da consulta reutilizada.
	var forma_transform: Transform3D = colisao_corpo.global_transform
	forma_transform.origin += posicao - global_position

	_consulta_obstaculo_contorno.transform = forma_transform

	var camada_chao: int = 1 << (camada_chao_contorno - 1)

	for contato in get_world_3d().direct_space_state.intersect_shape(
		_consulta_obstaculo_contorno,
		64
	):
		var corpo: CollisionObject3D = contato["collider"] as CollisionObject3D

		if corpo == null or corpo.is_in_group("Player3d"):
			continue

		if corpo is Area3D:
			if not corpo.is_in_group("hurtbox"):
				continue

			var dono: Node = corpo.get_parent()

			if corpo.has_meta("owner"):
				dono = corpo.get_meta("owner") as Node

			if (
				dono == self
				or dono == player
				or (dono != null and dono.is_in_group("Player3d"))
			):
				continue

			return true

		if corpo is PhysicsBody3D:
			if corpo is StaticBody3D and (corpo.collision_layer & camada_chao) != 0:
				if not _eh_porta_da_sala(corpo):
					continue

			return true

	return false

func _eh_porta_da_sala(corpo: CollisionObject3D) -> bool:
	if not is_instance_valid(ai.current_room):
		return false
	var sala: Room = ai.current_room
	return (corpo == sala.north_door or corpo == sala.south_door
		or corpo == sala.east_door or corpo == sala.west_door)

#==================================================
# VISUAL / ANIMAÇÃO
#==================================================

func atualizar_visual(direcao_movimento: Vector3, delta: float) -> void:
	if atacando:
		return

	if direcao_movimento.length_squared() > distancia_minima_rotacao * distancia_minima_rotacao:
		direcao_movimento = direcao_movimento.normalized()
		var angulo_alvo: float = atan2(direcao_movimento.x, direcao_movimento.z)

		model.rotation.y = rotate_toward(
			model.rotation.y,
			angulo_alvo,
			deg_to_rad(velocidade_rotacao) * delta
		)

		if animation_player.current_animation != &"Corrida":
			animation_player.play(&"Corrida")
	else:
		if animation_player.current_animation != &"idle":
			animation_player.play(&"idle")

#==================================================
# GRAVIDADE
#==================================================

func _aplicar_gravidade(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= ProjectSettings.get_setting("physics/3d/default_gravity") * delta
	else:
		velocity.y = -0.1

#==================================================
# DETECÇÃO DO PLAYER
#==================================================

func _on_detection_area_body_entered(body: Node3D) -> void:
	if body.is_in_group("Player3d"):
		player = body as CharacterBody3D
		_atualizar_exclusoes_obstaculo_contorno()
		ai.set_target(player)

func _on_detection_area_body_exited(_body: Node3D) -> void:
	pass

#==================================================
# ATAQUE
#==================================================

func atacar() -> void:
	if morto or atacando or not pode_atacar:
		return
	if not is_instance_valid(player):
		return

	pode_atacar = false
	atacando = true
	golpe_acertou = false
	avanco_iniciado = false
	avanco_bloqueado = false
	distancia_percorrida_avanco = 0.0
	direcao_avanco = Vector3.ZERO
	velocity.x = 0.0
	velocity.z = 0.0
	var direcao_player := player.global_position - global_position
	direcao_player.y = 0.0
	if direcao_player.length_squared() > 0.001:
		model.rotation.y = atan2(direcao_player.x, direcao_player.z)
	print("FANTASMA: iniciou ataque | dano=", dano, " | alcance=", distancia_ataque)
	animation_player.play(&"ataque", -1.0, velocidade_animacao_ataque)
	_audio_em_idle = false
	preparacao_ataque_iniciada.emit()

func _iniciar_avanco() -> void:
	avanco_iniciado = true
	preparacao_ataque_encerrada.emit()
	if not is_instance_valid(player):
		return

	# A direção é definida no início do avanço: o jogador pode desviar.
	direcao_avanco = player.global_position - global_position
	direcao_avanco.y = 0.0
	var distancia_horizontal: float = direcao_avanco.length()
	if distancia_horizontal <= 0.001:
		return
	direcao_avanco /= distancia_horizontal
	model.rotation.y = atan2(direcao_avanco.x, direcao_avanco.z)

	var duracao: float = maxf(0.01, fim_avanco - inicio_avanco)
	var tempo_para_acertar: float = maxf(0.01, minf(fim_golpe, fim_avanco) - inicio_avanco)
	# O percurso atravessa o raio do contorno e alcança o jogador ainda na janela de dano.
	alcance_avanco = maxf(
		distancia_horizontal + alcance_extra_avanco,
		maxf(0.0, distancia_horizontal - distancia_ataque + margem_acerto)
			* duracao / tempo_para_acertar
	)
	velocidade_avanco = alcance_avanco / duracao * animation_player.get_playing_speed()

func _aplicar_avanco(delta: float) -> void:
	if avanco_bloqueado or velocidade_avanco <= 0.0 or delta <= 0.0:
		return
	var restante: float = maxf(0.0, alcance_avanco - distancia_percorrida_avanco)
	var passo: float = minf(velocidade_avanco * delta, restante)
	if passo <= 0.0:
		return
	if not _trajeto_avanco_seguro(passo):
		# A animação continua, mas o corpo para antes do obstáculo ou da borda.
		avanco_bloqueado = true
		_inverter_sentido_contorno()
		return
	velocity.x = direcao_avanco.x * passo / delta
	velocity.z = direcao_avanco.z * passo / delta

func _trajeto_avanco_seguro(passo: float) -> bool:
	# Piso e forma de colisão são conferidos entre o ponto atual e a margem.
	return _trajeto_livre(direcao_avanco, passo + margem_borda_avanco)

func _tentar_acertar_golpe() -> void:
	if not is_instance_valid(player):
		return
	print("FANTASMA: janela | distância=", global_position.distance_to(player.global_position), " | alcance=", distancia_ataque)
	if global_position.distance_to(player.global_position) > distancia_ataque:
		return

	golpe_acertou = true
	print("FANTASMA: enviou dano=", dano)
	VitrolaSala.aplicar_golpe(player, self, dano)

func _on_animation_finished(nome_animacao: StringName) -> void:
	if nome_animacao != &"ataque" or not atacando:
		return

	atacando = false
	preparacao_ataque_encerrada.emit()
	if morto:
		return
	timer_attack.start(velocidade_ataque)

func _on_timer_attack_timeout() -> void:
	if morto:
		return
	pode_atacar = true

#==================================================
# RECEBER DANO
#==================================================

func receive_damage(damage: float, attacker = null, weapon_data = null) -> void:
	if morto:
		return

	if is_instance_valid(attacker) and attacker.is_in_group("Player3d"):
		if damage > 0.0:
			VitrolaSala.ao_receber_dano(self, attacker)
		player = attacker
		_atualizar_exclusoes_obstaculo_contorno()
		ai.set_target(attacker)

	if damage <= 0.0:
		return

	vida -= damage
	IMPACTO_VISUAL.tocar(self, model)
	timer_invulnerability.start()
	_criar_texto_dano(damage)

	if vida <= 0.0:
		die()

#==================================================
# TEXTO DE DANO
#==================================================

var dano_texto = preload("res://Assets/Scenes/UI/information/retorno/DamageText.tscn")

func _criar_texto_dano(dano_recebido: float) -> void:
	var texto = dano_texto.instantiate()
	get_tree().root.add_child(texto)
	texto.configurar(dano_recebido, self)

#==================================================
# MORTE
#==================================================


func die() -> void:
	if morto:
		return

	morto = true
	IMPACTO_VISUAL.morrer(self, model)
	_audio_em_idle = false
	preparacao_ataque_encerrada.emit()

	Global.inimigos_mortos += 1

	# Entregar recompensa
	var recompensa: Node = get_node_or_null("RecompensaInimigo")
	if recompensa != null and recompensa.has_method("entregar_recompensa"):
		recompensa.call("entregar_recompensa")

	var enemy_ai: EnemyAI = get_node_or_null("EnemyAI") as EnemyAI
	if enemy_ai != null:
		enemy_ai.notify_room_defeated()

	queue_free()
