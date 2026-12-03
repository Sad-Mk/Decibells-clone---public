extends CharacterBody3D

const IMPACTO_VISUAL = preload("res://Assets/Scripts/Enemies/3D/enemy_hit_feedback.gd")

#==================================================
# EVENTOS OBSERVADOS PELO AUDIOMANAGER
#==================================================

signal ataque_iniciado
signal ataque_acertou
signal ataque_errou
signal morreu
signal entrou_idle
signal comecou_andar
signal comecou_perseguir

# Apenas controla mudancas de estado para os sons de movimento.
# Nao altera o estado ou a logica do EnemyAI.
var _estado_audio: StringName = &""

#==================================================
# CONFIGURACOES
#==================================================

var speed: float = 0.0
var distancia_ataque: float = Global.save_data["enemies"]["carcere"]["distanciaAtaque"]
var vida_max: float = Global.save_data["enemies"]["carcere"]["vida"]["max"]

#==================================================
# VISUAL
#==================================================

@export_category("Visual")
@export var velocidade_rotacao: float = 100.0
@export var distancia_minima_rotacao: float = 0.1

@export_category("Ataque")
@export_range(0.0, 5.83, 0.01) var inicio_golpe: float = 2.40
@export_range(0.0, 5.83, 0.01) var fim_golpe: float = 2.80
@export_range(0.1, 10.0, 0.1) var velocidade_animacao_ataque: float = 5.0

@export_category("Recuo comandado")
@export_flags_3d_physics var camadas_chao_recuo: int = 3

#==================================================
# ESTADO
#==================================================

var vida: float
var morto := false
var pode_atacar := true
var atacando := false
var golpe_acertou := false

var player: CharacterBody3D = null

# A ordem do Carcereiro toma o movimento temporariamente, sem alterar o EnemyAI.
var _recuando_por_comando: bool = false
var _alvo_recuo_comando: CharacterBody3D = null
var _tempo_recuo_comando: float = 0.0
var _distancia_alvo_recuo_comando: float = 0.0
var _velocidade_recuo_comando: float = 0.0
var _ia_ativa_antes_comando: bool = false
var _altura_caminho_antes_comando: float = 0.0
var _tempo_caminho_recuo: float = 0.0
var _tem_caminho_recuo: bool = false

#==================================================
# DADOS
#==================================================

var dano: float = Global.save_data["enemies"]["carcere"]["dano"]
var velocidade_ataque: float = Global.save_data["enemies"]["carcere"]["velocidadeAtaque"]

#==================================================
# NOS
#==================================================

@onready var hurtbox: Area3D = $Hurtbox
@onready var hitbox: Area3D = $Hitbox
@onready var detection_area: Area3D = $DetectionArea
@onready var model: Node3D = $Model
@onready var animation_player: AnimationPlayer = $Model/carcere/AnimationPlayer
@onready var ray_cast_3d: RayCast3D = $RayCast3D
@onready var timer_attack: Timer = $TimerAttack
@onready var timer_invulnerability: Timer = $TimerInvulnerability
@onready var ai: EnemyAI = $EnemyAI
@onready var navigation_agent: NavigationAgent3D = $NavigationAgent3D

#==================================================
# READY
#==================================================

func _enter_tree() -> void:
	# Garante o grupo em todas as instancias desta cena.
	# O AudioManager conecta os sinais antes do primeiro evento do inimigo.
	add_to_group(&"audio_carcere")


func _ready():
	add_to_group(&"carceres")

	animation_player.speed_scale = 1.0
	animation_player.animation_finished.connect(_on_animation_finished)
	if not timer_attack.timeout.is_connected(_on_timer_attack_timeout):
		timer_attack.timeout.connect(_on_timer_attack_timeout)
	vida = vida_max
	speed = float(Global.save_data["enemies"]["carcere"]["velocidadeMovimento"])
	ai.attack_distance = distancia_ataque

	# Hurtbox
	hurtbox.add_to_group("hurtbox")
	hurtbox.set_meta("owner", self)

	# Hitbox
	hitbox.add_to_group("hitbox")
	hitbox.set_meta("owner", self)

#==================================================
# MOVIMENTO
#==================================================

func _physics_process(delta: float) -> void:
	if morto:
		return

	if _recuando_por_comando:
		_processar_recuo_comando(delta)

	if atacando:
		velocity.x = 0.0
		velocity.z = 0.0

	var direcao_visual := Vector3(velocity.x, 0.0, velocity.z)

	_aplicar_gravidade(delta)
	BocalOuro.mover(self)

	if atacando and not golpe_acertou:
		var momento: float = animation_player.current_animation_position
		if momento >= inicio_golpe and momento <= fim_golpe:
			_tentar_acertar_golpe()

	atualizar_visual(direcao_visual, delta)
	_atualizar_audio_movimento()

#==================================================
# AUDIO DE MOVIMENTO
#==================================================

func _atualizar_audio_movimento() -> void:
	if morto:
		return
	if atacando:
		_estado_audio = &"ataque"
		return

	# A velocidade real evita som de caminhada ao empurrar uma parede.
	var movimento_real := get_real_velocity()
	movimento_real.y = 0.0
	var esta_movendo: bool = (
		movimento_real.length_squared()
		> distancia_minima_rotacao * distancia_minima_rotacao
	)
	var novo_estado: StringName = &"idle"
	if esta_movendo:
		# Adaptador entre o estado real da IA e os eventos de audio.
		# Estados novos devem ser classificados aqui, conforme seu comportamento.
		match ai.state:
			EnemyAI.State.IDLE:
				novo_estado = &"idle"
			EnemyAI.State.WANDER, EnemyAI.State.RETREAT:
				# Nao existe um arquivo especifico de recuo no catalogo atual.
				novo_estado = &"andando"
			EnemyAI.State.CHASE, EnemyAI.State.CIRCLE, EnemyAI.State.ATTACK:
				# ATTACK tambem pode se aproximar do alvo antes de iniciar o golpe.
				novo_estado = &"perseguindo"
			_:
				# Estado ainda nao mapeado: utiliza o som comum de movimento.
				novo_estado = &"andando"

	if novo_estado == _estado_audio:
		return
	_estado_audio = novo_estado

	match novo_estado:
		&"idle":
			entrou_idle.emit()
		&"andando":
			comecou_andar.emit()
		&"perseguindo":
			comecou_perseguir.emit()

#==================================================
# ANIMACAO / ROTACAO
#==================================================

func atualizar_visual(direcao: Vector3, delta: float) -> void:
	if atacando:
		return

	direcao.y = 0.0

	if direcao.length_squared() > distancia_minima_rotacao * distancia_minima_rotacao:
		direcao = direcao.normalized()

		var angulo_alvo: float = atan2(
			direcao.x,
			direcao.z
		)

		model.rotation.y = rotate_toward(
			model.rotation.y,
			angulo_alvo,
			deg_to_rad(velocidade_rotacao) * delta
		)
		animation_player.play("walk")
	else:
		if animation_player.current_animation != "idle":
			animation_player.play("idle")

#==================================================
# GRAVIDADE
#==================================================

func _aplicar_gravidade(delta):
	if not is_on_floor():
		velocity.y -= ProjectSettings.get_setting(
			"physics/3d/default_gravity"
		) * delta
	else:
		velocity.y = -0.1

#==================================================
# DETECCAO DO PLAYER
#==================================================

func _on_detection_area_body_entered(body):
	if body.is_in_group("Player3d"):
		player = body
		$EnemyAI.set_target(body)


func _on_detection_area_body_exited(body):
	pass

#==================================================
# ATAQUE
#==================================================

func _on_timer_attack_timeout() -> void:
	if morto:
		return
	pode_atacar = true


func atacar() -> void:
	if morto or _recuando_por_comando or atacando or not pode_atacar:
		return

	if not is_instance_valid(player):
		return

	pode_atacar = false
	atacando = true
	golpe_acertou = false
	_estado_audio = &"ataque"
	velocity.x = 0.0
	velocity.z = 0.0

	animation_player.play(&"Attack", -1.0, velocidade_animacao_ataque)
	# Uma oportunidade de som por ataque, inclusive se o golpe nao acertar.
	ataque_iniciado.emit()


func _tentar_acertar_golpe() -> void:
	if morto or _recuando_por_comando or not is_instance_valid(player):
		return

	if global_position.distance_to(player.global_position) > distancia_ataque:
		return

	golpe_acertou = true
	VitrolaSala.aplicar_golpe(player, self, dano)
	# Segue a regra de acerto existente: alcance valido e chamada de dano.
	# Confirmar dano aceito em i-frames requer o retorno de receive_damage.
	ataque_acertou.emit()


func _on_animation_finished(nome_animacao: StringName) -> void:
	if nome_animacao != &"Attack" or not atacando:
		return
	atacando = false
	if morto:
		return

	# O erro so e confirmado quando toda a animacao do golpe termina.
	if not golpe_acertou:
		ataque_errou.emit()

	timer_attack.start(velocidade_ataque)

#==================================================
# ORDEM DE RECUO DO CARCEREIRO
#==================================================

func carcereiro_esta_pressionando_player(alvo: CharacterBody3D, distancia: float) -> bool:
	if (
		morto or _recuando_por_comando or is_queued_for_deletion()
		or not is_instance_valid(alvo) or alvo.get("morto") == true
		or not is_instance_valid(ai) or not ai.is_physics_processing()
	):
		return false
	# O alvo antigo salvo no Carcere nao basta: confere a decisao atual da IA.
	if ai.target != alvo:
		return false
	if not atacando and ai.state not in [
		EnemyAI.State.CHASE, EnemyAI.State.CIRCLE, EnemyAI.State.ATTACK
	]:
		return false
	var ate_alvo: Vector3 = global_position - alvo.global_position
	ate_alvo.y = 0.0
	return ate_alvo.length_squared() <= distancia * distancia


func carcereiro_comandar_recuo(
	alvo: CharacterBody3D, distancia: float, duracao: float, velocidade: float
	) -> bool:
	if morto or not is_instance_valid(alvo) or alvo.get("morto") == true:
		return false
	if duracao <= 0.0 or distancia <= 0.0 or velocidade <= 0.0:
		return false
	if not _recuando_por_comando:
		_ia_ativa_antes_comando = ai.is_physics_processing()
		_altura_caminho_antes_comando = navigation_agent.path_height_offset
	# Interrompe o golpe sem deixar a janela de dano ou o cooldown presos.
	if atacando:
		atacando = false
		golpe_acertou = true
		animation_player.stop()
		timer_attack.start(velocidade_ataque)
	_recuando_por_comando = true
	_alvo_recuo_comando = alvo
	player = alvo
	_tempo_recuo_comando = duracao
	_velocidade_recuo_comando = velocidade
	var diferenca: Vector3 = global_position - alvo.global_position
	diferenca.y = 0.0
	_distancia_alvo_recuo_comando = diferenca.length() + distancia
	_tempo_caminho_recuo = 0.0
	_tem_caminho_recuo = false
	ai.set_physics_process(false)
	ai.target = alvo
	ai.state = EnemyAI.State.RETREAT
	velocity.x = 0.0
	velocity.z = 0.0
	return true


func _processar_recuo_comando(delta: float) -> void:
	_tempo_recuo_comando = maxf(0.0, _tempo_recuo_comando - delta)
	if (
		_tempo_recuo_comando <= 0.0 or not is_instance_valid(_alvo_recuo_comando)
		or _alvo_recuo_comando.get("morto") == true
	):
		_encerrar_recuo_comando()
		return
	var afastamento: Vector3 = global_position - _alvo_recuo_comando.global_position
	afastamento.y = 0.0
	if afastamento.length() >= _distancia_alvo_recuo_comando:
		_encerrar_recuo_comando()
		return
	if afastamento.length_squared() <= 0.0001:
		afastamento = global_basis.z
		afastamento.y = 0.0
	var direcao_fuga: Vector3 = afastamento.normalized()
	var direcao_movimento: Vector3 = direcao_fuga
	var mapa: RID = navigation_agent.get_navigation_map()
	if mapa.is_valid() and NavigationServer3D.map_get_iteration_id(mapa) > 0:
		_tempo_caminho_recuo -= delta
		if _tempo_caminho_recuo <= 0.0:
			_tempo_caminho_recuo = 0.2
			_tem_caminho_recuo = false
			var piso: Vector3 = NavigationServer3D.map_get_closest_point(mapa, global_position)
			navigation_agent.path_height_offset = piso.y - global_position.y
			for angulo in [0.0, -PI / 4.0, PI / 4.0, -PI / 2.0, PI / 2.0]:
				var direcao_destino: Vector3 = direcao_fuga.rotated(Vector3.UP, angulo)
				var destino: Vector3 = NavigationServer3D.map_get_closest_point(
					mapa, global_position + direcao_destino * 3.0
				)
				var ate_destino: Vector3 = destino - global_position
				ate_destino.y = 0.0
				if ate_destino.dot(direcao_fuga) <= 0.1:
					continue
				navigation_agent.target_position = destino
				_tem_caminho_recuo = true
				break
		if _tem_caminho_recuo:
			var proximo: Vector3 = navigation_agent.get_next_path_position()
			var ate_proximo: Vector3 = proximo - global_position
			ate_proximo.y = 0.0
			if ate_proximo.length_squared() > 0.0001:
				direcao_movimento = ate_proximo.normalized()
	# A fisica continua ativa: paredes bloqueiam e a previsao de chao evita quedas.
	var passo: float = maxf(0.15, _velocidade_recuo_comando * delta * 2.0)
	var direcao_segura: Vector3 = Vector3.ZERO
	for candidata in [
		direcao_movimento, direcao_fuga,
		direcao_fuga.rotated(Vector3.UP, -PI / 4.0),
		direcao_fuga.rotated(Vector3.UP, PI / 4.0)
	]:
		if test_move(global_transform, candidata * passo):
			continue
		if not _tem_chao_para_recuo(global_position + candidata * passo):
			continue
		direcao_segura = candidata
		break
	velocity.x = direcao_segura.x * _velocidade_recuo_comando
	velocity.z = direcao_segura.z * _velocidade_recuo_comando

func _tem_chao_para_recuo(posicao: Vector3) -> bool:
	var altura_chao: float = global_position.y
	if is_on_floor():
		for indice in range(get_slide_collision_count()):
			var colisao: KinematicCollision3D = get_slide_collision(indice)
			if colisao.get_normal().dot(Vector3.UP) > 0.5:
				altura_chao = colisao.get_position().y
				break
	var ignorados: Array[RID] = [get_rid()]
	for tentativa in range(8):
		var raio: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			Vector3(posicao.x, altura_chao + 0.5, posicao.z),
			Vector3(posicao.x, altura_chao - 1.0, posicao.z),
			camadas_chao_recuo, ignorados
		)
		var contato: Dictionary = get_world_3d().direct_space_state.intersect_ray(raio)
		if contato.is_empty():
			return false
		if contato.get("collider") is CharacterBody3D:
			ignorados.append(contato["rid"])
			continue
		var normal: Vector3 = contato["normal"]
		return normal.dot(Vector3.UP) > 0.5
	return false

func _encerrar_recuo_comando() -> void:
	_recuando_por_comando = false
	_alvo_recuo_comando = null
	_tem_caminho_recuo = false
	velocity.x = 0.0
	velocity.z = 0.0
	navigation_agent.path_height_offset = _altura_caminho_antes_comando
	if not is_instance_valid(ai) or morto:
		return
	if is_instance_valid(player) and player.get("morto") != true:
		ai.set_target(player)
		ai.state = EnemyAI.State.CHASE
	else:
		ai.target = null
		ai.state = EnemyAI.State.WANDER
	ai.set_physics_process(_ia_ativa_antes_comando)

#==================================================
# RECEBER DANO
#==================================================

func receive_damage(
	damage: float,
	attacker = null,
	weapon_data = null
	):
	if morto:
		return

	if is_instance_valid(attacker):
		if damage > 0.0:
			VitrolaSala.ao_receber_dano(self, attacker)
		if attacker.is_in_group("Player3d"):
			player = attacker
			$EnemyAI.set_target(attacker)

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

var dano_texto = preload(
	"res://Assets/Scenes/UI/information/retorno/DamageText.tscn"
)


func _criar_texto_dano(dano_recebido):
	var texto = dano_texto.instantiate()
	get_tree().root.add_child(texto)
	texto.configurar(dano_recebido, self)

#==================================================
# MORTE
#==================================================


func die():
	if morto:
		return

	morto = true
	IMPACTO_VISUAL.morrer(self, model)
	_estado_audio = &"morto"

	# Mantém o evento de morte para os outros observadores do jogo.
	morreu.emit()

	Global.inimigos_mortos += 1

	# ========================================================
	# RECOMPENSAS
	# ========================================================

	var recompensa: Node = get_node_or_null("RecompensaInimigo")

	if recompensa != null and recompensa.has_method("entregar_recompensa"):
		recompensa.call("entregar_recompensa")

	# ========================================================
	# AVISAR A SALA
	# ========================================================

	var enemy_ai: EnemyAI = get_node_or_null("EnemyAI") as EnemyAI

	if enemy_ai != null:
		enemy_ai.notify_room_defeated()

	# Remove o inimigo somente depois de processar a recompensa.
	queue_free()
