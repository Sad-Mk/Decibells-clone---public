extends CharacterBody3D

const IMPACTO_VISUAL = preload("res://Assets/Scripts/Enemies/3D/enemy_hit_feedback.gd")

signal entrou_idle
signal ataque_iniciado
signal som_ataque_encerrado

var _audio_em_idle: bool = false

# O EnemyAI compartilhado cuida da perseguição. Ataque e recuo são deste inimigo.

@export_category("Atributos")
@export var vida_max: float = 50.0
@export var dano: float = 10.0
@export var speed: float = 3.5
@export var distancia_ataque: float = 2.0

@export_category("Animação")
@export var velocidade_rotacao: float = 360.0

@export_category("Ataque")
@export_range(0.0, 5.0, 0.01) var inicio_golpe: float = 2.20
@export_range(0.0, 5.0, 0.01) var fim_golpe: float = 2.50
@export_range(0.1, 5.0, 0.1) var multiplicador_avanco: float = 2.0
@export_range(0.01, 1.0, 0.01) var duracao_avanco: float = 0.12
@export_range(0.1, 3.0, 0.05) var raio_acerto: float = 0.90
@export_range(0.0, 10.0, 0.1) var intervalo_ataques: float = 1.0

@export_category("Recuo")
@export_range(0.0, 20.0, 0.1) var velocidade_recuo: float = 12.0
@export_range(0.0, 3.0, 0.01) var duracao_recuo: float = 0.35

var vida: float
var morto := false
var pode_atacar := true
var atacando := false
var recuando := false
var recuo_terminado := false
var golpe_acertou := false
var avanco_iniciado := false
var momento_anterior: float = 0.0
var tempo_recuo: float = 0.0
var direcao_avanco := Vector3.ZERO
var direcao_recuo := Vector3.ZERO
var player: CharacterBody3D = null

var anim_idle: StringName = &""
var anim_walk: StringName = &""
var anim_attack: StringName = &""

@onready var hurtbox: Area3D = $Hurtbox
@onready var hitbox: Area3D = $Hitbox
@onready var detection_area: Area3D = $DetectionArea
@onready var model: Node3D = $Model
@onready var animation_player: AnimationPlayer = find_child("AnimationPlayer", true, false) as AnimationPlayer
@onready var timer_attack: Timer = $TimerAttack
@onready var ai: EnemyAI = $EnemyAI


func _enter_tree() -> void:
	add_to_group(&"audio_toureiro")


func _ready() -> void:
	vida = vida_max
	ai.attack_pattern = EnemyAI.AttackPattern.CHASE_ATTACK
	ai.attack_distance = distancia_ataque
	ai.retreat_after_attack = false

	hurtbox.add_to_group("hurtbox")
	hurtbox.set_meta("owner", self)
	hitbox.add_to_group("hitbox")
	hitbox.set_meta("owner", self)

	if not detection_area.body_entered.is_connected(_on_detection_area_body_entered):
		detection_area.body_entered.connect(_on_detection_area_body_entered)

	timer_attack.one_shot = true
	if not timer_attack.timeout.is_connected(_on_timer_attack_timeout):
		timer_attack.timeout.connect(_on_timer_attack_timeout)

	if animation_player == null:
		push_error("Toureiro: AnimationPlayer não encontrado no modelo importado.")
		return

	anim_idle = _encontrar_animacao("idle")
	anim_walk = _encontrar_animacao("walk")
	anim_attack = _encontrar_animacao("attack")
	if anim_idle == &"" or anim_walk == &"" or anim_attack == &"":
		push_error("Toureiro: animações idle, walk e attack não encontradas. Disponíveis: " + str(animation_player.get_animation_list()))
		return

	# A animação de ataque precisa encerrar para liberar a perseguição.
	var ataque: Animation = animation_player.get_animation(anim_attack)
	if ataque.length < fim_golpe:
		push_error("Toureiro: a animação attack termina antes da janela de dano.")
	ataque.loop_mode = Animation.LOOP_NONE
	animation_player.play(anim_idle)


func _encontrar_animacao(nome: String) -> StringName:
	var simples := StringName(nome)
	if animation_player.has_animation(simples):
		return simples
	for chave in animation_player.get_animation_list():
		if String(chave).get_file() == nome:
			return StringName(chave)
	return &""


func _physics_process(delta: float) -> void:
	if morto:
		return

	var posicao_anterior := global_position
	var verificar_golpe_este_quadro := false
	var terminar_recuo_apos_mover := false

	if atacando:
		velocity.x = 0.0
		velocity.z = 0.0
		var momento: float = animation_player.current_animation_position

		if momento < inicio_golpe:
			_olhar_para_player()

		# A janela de dano continua [2.20, 2.50]. O avanço percorre a mesma
		# distância em menos tempo, sem acelerar a preparação ou a recuperação.
		verificar_golpe_este_quadro = (
			minf(momento, fim_golpe) > maxf(momento_anterior, inicio_golpe)
		)
		var fim_avanco: float = minf(
			fim_golpe, inicio_golpe + maxf(duracao_avanco, 0.01)
		)
		var tempo_avanco := maxf(
			0.0,
			minf(momento, fim_avanco) - maxf(momento_anterior, inicio_golpe)
		)
		if tempo_avanco > 0.0 and fim_avanco > inicio_golpe:
			if not avanco_iniciado:
				_iniciar_avanco()
			var velocidade_quadro := (
				distancia_ataque * multiplicador_avanco
				* tempo_avanco / (fim_avanco - inicio_golpe) / delta
			)
			velocity.x = direcao_avanco.x * velocidade_quadro
			velocity.z = direcao_avanco.z * velocidade_quadro
		elif momento >= fim_golpe and not recuo_terminado and not verificar_golpe_este_quadro:
			if not recuando:
				_iniciar_recuo()
			var tempo_movimento := minf(delta, maxf(0.0, duracao_recuo - tempo_recuo))
			velocity.x = direcao_recuo.x * velocidade_recuo * tempo_movimento / delta
			velocity.z = direcao_recuo.z * velocidade_recuo * tempo_movimento / delta
			tempo_recuo += tempo_movimento
			terminar_recuo_apos_mover = tempo_recuo >= duracao_recuo

		momento_anterior = momento
	else:
		_atualizar_visual(delta)

	if not is_on_floor():
		velocity += get_gravity() * delta
	else:
		velocity.y = -0.1

	BocalOuro.mover(self)

	if verificar_golpe_este_quadro and not golpe_acertou:
		_tentar_acertar_golpe(posicao_anterior, global_position)

	if terminar_recuo_apos_mover:
		recuando = false
		recuo_terminado = true
		velocity.x = 0.0
		velocity.z = 0.0
		som_ataque_encerrado.emit()

	_atualizar_audio_idle()


func _atualizar_audio_idle() -> void:
	var esta_em_idle: bool = (
		not morto and not atacando and not recuando
		and is_instance_valid(animation_player) and anim_idle != &""
		and animation_player.current_animation == anim_idle
	)
	if esta_em_idle == _audio_em_idle:
		return
	_audio_em_idle = esta_em_idle
	if esta_em_idle:
		entrou_idle.emit()


func _atualizar_visual(delta: float) -> void:
	var direcao := Vector3(velocity.x, 0.0, velocity.z)
	if direcao.length_squared() > 0.01:
		model.rotation.y = rotate_toward(
			model.rotation.y,
			atan2(direcao.x, direcao.z),
			deg_to_rad(velocidade_rotacao) * delta
		)
		hitbox.rotation.y = model.rotation.y
		_tocar_animacao(anim_walk)
	else:
		_tocar_animacao(anim_idle)


func _tocar_animacao(nome: StringName) -> void:
	if animation_player == null or nome == &"":
		return
	if animation_player.current_animation != nome or not animation_player.is_playing():
		animation_player.play(nome)


func _olhar_para_player() -> void:
	if not is_instance_valid(player):
		return
	var direcao := player.global_position - global_position
	direcao.y = 0.0
	if direcao.length_squared() > 0.0001:
		model.rotation.y = atan2(direcao.x, direcao.z)
		hitbox.rotation.y = model.rotation.y


func _on_detection_area_body_entered(body: Node3D) -> void:
	if not body.is_in_group("Player3d") or not body is CharacterBody3D:
		return
	player = body as CharacterBody3D
	ai.set_target(player)


func atacar() -> void:
	if morto or atacando or not pode_atacar or not is_instance_valid(player):
		return
	if animation_player == null or anim_attack == &"":
		return

	pode_atacar = false
	atacando = true
	recuando = false
	recuo_terminado = false
	golpe_acertou = false
	avanco_iniciado = false
	direcao_avanco = Vector3.ZERO
	direcao_recuo = Vector3.ZERO
	momento_anterior = 0.0
	tempo_recuo = 0.0
	velocity.x = 0.0
	velocity.z = 0.0
	_olhar_para_player()

	# Só este inimigo pausa a própria IA enquanto ataca e recua.
	ai.set_physics_process(false)
	animation_player.stop()
	animation_player.play(anim_attack)
	_audio_em_idle = false
	ataque_iniciado.emit()

	if not animation_player.animation_finished.is_connected(_on_animation_finished):
		animation_player.animation_finished.connect(_on_animation_finished)


func _iniciar_avanco() -> void:
	avanco_iniciado = true
	if is_instance_valid(player):
		direcao_avanco = player.global_position - global_position
		direcao_avanco.y = 0.0
	if direcao_avanco.length_squared() <= 0.0001:
		direcao_avanco = Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y))
	direcao_avanco = direcao_avanco.normalized()
	model.rotation.y = atan2(direcao_avanco.x, direcao_avanco.z)
	hitbox.rotation.y = model.rotation.y


func _tentar_acertar_golpe(origem: Vector3, destino: Vector3) -> void:
	if not is_instance_valid(player) or not player.has_method("receive_damage"):
		return
	if absf(player.global_position.y - global_position.y) > 2.0:
		return

	# Usa todo o trajeto percorrido neste quadro para não pular o jogador.
	var deslocamento := destino - origem
	deslocamento.y = 0.0
	var ate_player := player.global_position - origem
	ate_player.y = 0.0
	var distancia_frontal := ate_player.dot(direcao_avanco)
	if distancia_frontal < -raio_acerto or distancia_frontal > deslocamento.length() + distancia_ataque:
		return

	var fracao := 0.0
	if deslocamento.length_squared() > 0.0001:
		fracao = clampf(ate_player.dot(deslocamento) / deslocamento.length_squared(), 0.0, 1.0)
	var ponto_mais_proximo := origem + deslocamento * fracao
	var separacao := player.global_position - ponto_mais_proximo
	separacao.y = 0.0
	if separacao.length() > raio_acerto:
		return

	golpe_acertou = true
	VitrolaSala.aplicar_golpe(player, self, dano)


func _iniciar_recuo() -> void:
	recuando = true
	tempo_recuo = 0.0
	# Volta pela direção inversa da investida, mesmo se o jogador mudar de lado.
	# O modelo mantém a orientação do golpe durante todo o recuo.
	if direcao_avanco.length_squared() > 0.0001:
		direcao_recuo = -direcao_avanco
	else:
		direcao_recuo = -Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y))
	direcao_recuo = direcao_recuo.normalized()


func _on_animation_finished(nome: StringName) -> void:
	if nome != anim_attack or not atacando:
		return
	atacando = false
	recuando = false
	recuo_terminado = true
	velocity.x = 0.0
	velocity.z = 0.0
	som_ataque_encerrado.emit()
	if morto:
		return

	ai.state = EnemyAI.State.CHASE if is_instance_valid(ai.target) else EnemyAI.State.WANDER
	ai.set_physics_process(true)
	if intervalo_ataques > 0.0:
		timer_attack.start(intervalo_ataques)
	else:
		pode_atacar = true


func _on_timer_attack_timeout() -> void:
	if not morto:
		pode_atacar = true


func receive_damage(damage: float, attacker = null, _weapon_data = null) -> void:
	if morto or recuando or damage <= 0.0:
		return
	if is_instance_valid(attacker) and attacker.is_in_group("Player3d") and attacker is CharacterBody3D:
		VitrolaSala.ao_receber_dano(self, attacker)
		player = attacker as CharacterBody3D
		if not atacando:
			ai.set_target(player)

	vida -= damage
	IMPACTO_VISUAL.tocar(self, model)
	_criar_texto_dano(damage)
	if vida <= 0.0:
		die()


const DANO_TEXTO: PackedScene = preload("res://Assets/Scenes/UI/information/retorno/DamageText.tscn")

func _criar_texto_dano(dano_recebido: float) -> void:
	var texto = DANO_TEXTO.instantiate()
	get_tree().root.add_child(texto)
	texto.configurar(dano_recebido, self)



func die() -> void:
	if morto:
		return

	morto = true
	IMPACTO_VISUAL.morrer(self, model)
	_audio_em_idle = false
	som_ataque_encerrado.emit()

	Global.inimigos_mortos += 1

	# Entregar recompensa
	var recompensa: Node = get_node_or_null("RecompensaInimigo")
	if recompensa != null and recompensa.has_method("entregar_recompensa"):
		recompensa.call("entregar_recompensa")

	ai.notify_room_defeated()
	queue_free()
