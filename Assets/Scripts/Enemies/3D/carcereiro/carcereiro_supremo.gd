extends CharacterBody3D

const IMPACTO_VISUAL = preload("res://Assets/Scripts/Enemies/3D/enemy_hit_feedback.gd")

# Moveset completo: Corte Rapido, Dash, Grito Desmoralizador e Comandar.
# O EnemyAI permanece na cena para conservar o vinculo com a sala.
enum Estado {
	PARADO, PERSEGUINDO, ATAQUE_RAPIDO,
	DASH_WINDUP, DASH_CORRENDO, DASH_CARREGANDO, DASH_BUMP, GRITO, COMANDAR, MORTO
}

signal vida_alterada(vida_atual: float, vida_maxima: float)
signal morreu
signal entrou_idle
signal corte_rapido_iniciado
signal preparacao_dash_iniciada
signal impacto_dash
signal grito_iniciado
signal comandar_iniciado

var _audio_em_idle: bool = false

@export_category("Atributos")
@export var vida_max: float = 500.0
@export var dano: float = 10.0
@export var speed: float = 3.0

@export_category("Deteccao e perseguicao")
@export_range(1.0, 50.0, 0.5) var alcance_deteccao: float = 12.0
@export_range(0.2, 5.0, 0.05) var distancia_parada: float = 1.4
@export_range(0.0, 1.0, 0.05) var margem_reaproximacao: float = 0.25
@export_range(0.05, 1.0, 0.05) var intervalo_navegacao: float = 0.2

@export_category("Corte Rapido")
@export var animacao_ataque_rapido: StringName = &"QuickAttack"
@export_range(0.1, 3.0, 0.05) var velocidade_ataque_rapido: float = 1.5
@export_range(0.2, 5.0, 0.05) var distancia_ataque_rapido: float = 1.8
@export_range(0.0, 10.0, 0.1) var multiplicador_ataque_rapido: float = 1.5
@export_range(0.0, 20.0, 0.1) var cooldown_ataque_rapido: float = 2.0
@export_range(0.0, 10.0, 0.01) var inicio_dano_ataque_rapido: float = 0.8
@export_range(0.01, 10.0, 0.01) var fim_dano_ataque_rapido: float = 1.14

@export_category("Dash")
@export var animacao_dash_windup: StringName = &"DashWindUp"
@export var animacao_dash_attack: StringName = &"DashAttack"
@export var animacao_dash_bump: StringName = &"DashBump"
@export_range(0.1, 5.0, 0.01) var duracao_preparacao_dash: float = 0.85
@export_range(0.1, 20.0, 0.1) var velocidade_dash: float = 5.0
@export_range(0.1, 10.0, 0.1) var duracao_corrida_dash: float = 4.0
@export_range(0.0, 30.0, 0.5) var cooldown_dash: float = 8.0
@export_range(0.1, 20.0, 0.1) var distancia_minima_dash: float = 2.5
@export_range(0.1, 40.0, 0.5) var distancia_maxima_dash: float = 10.0
@export_range(0.0, 10.0, 0.1) var multiplicador_dano_dash: float = 3.0
@export_range(0.0, 1.0, 0.05) var fator_lentidao_dash: float = 0.5
@export_range(0.0, 10.0, 0.1) var duracao_lentidao_dash: float = 2.0
@export_range(0.0, 5.0, 0.01) var instante_soltura_dash: float = 0.36
@export_range(0.6, 2.0, 0.05) var distancia_player_carregado: float = 0.95
@export_flags_3d_physics var camadas_parede_dash: int = 3
@export_range(5.0, 150.0, 1.0) var alcance_busca_parede: float = 80.0
@export var manter_dash_na_sala: bool = true
@export_range(0.0, 0.2, 0.01) var margem_limite_sala_dash: float = 0.02

@export_category("Grito Desmoralizador")
@export var animacao_grito: StringName = &"Demoralize"
@export var gritar_ao_iniciar_combate: bool = true
@export_range(0.0, 10.0, 0.01) var instante_efeito_grito: float = 1.6
@export_range(0.0, 60.0, 0.5) var cooldown_grito: float = 15.0
@export_range(0.0, 100.0, 1.0) var perda_folego_grito: float = 20.0
@export_range(0.0, 1.0, 0.05) var fator_lentidao_grito: float = 0.5
@export_range(0.0, 10.0, 0.1) var duracao_efeitos_grito: float = 2.0
@export_range(1.0, 50.0, 0.5) var distancia_longa_grito: float = 10.0
# CombatArea e encontrada automaticamente; o raio so vale se a sala nao tiver area.
@export_node_path("Area3D") var area_sala_grito: NodePath
@export_range(1.0, 150.0, 1.0) var alcance_grito_sem_area: float = 50.0

@export_category("Comandar")
@export var animacao_comandar: StringName = &"CommandRetreat"
@export_range(0.0, 10.0, 0.01) var instante_ordem_comandar: float = 0.6
@export_range(0.0, 60.0, 0.5) var cooldown_comandar: float = 20.0
@export_range(0.0, 20.0, 0.5) var espera_sem_ataque_comandar: float = 5.0
# Distancia entre um Carcere em combate e o Sonata para justificar a ordem.
@export_range(0.5, 20.0, 0.5) var distancia_carceres_para_comandar: float = 4.0
@export_range(0.5, 15.0, 0.5) var distancia_recuo_comandar: float = 3.0
@export_range(0.1, 10.0, 0.1) var duracao_recuo_comandar: float = 2.0
@export_range(0.1, 15.0, 0.1) var velocidade_recuo_comandar: float = 4.0
# Se o Dash estiver pronto ao emitir a ordem, fortalece somente o proximo Dash.
@export var fortalecer_dash_apos_comandar: bool = true
@export_range(0.1, 20.0, 0.1) var velocidade_dash_comandar: float = 6.0
@export_range(0.0, 100.0, 1.0) var dano_dash_comandar: float = 40.0

@export_category("Visual e animacoes")
@export var animacao_parado: StringName = &"Idle"
@export var animacao_andando: StringName = &"Walking"
@export_range(1.0, 1080.0, 1.0) var velocidade_rotacao: float = 540.0
@export_range(1.0, 20.0, 0.5) var suavidade_rotacao: float = 10.0
# O corpo e as hitboxes usam +Z como frente; este ajuste so alinha a malha.
@export_range(-180.0, 180.0, 1.0) var ajuste_rotacao_modelo_graus: float = 0.0

@export_category("Diagnostico")
@export var mostrar_debug: bool = true
@export var diagnosticar_movimento: bool = false

var vida: float = 0.0
var morto: bool = false
var atacando: bool = false
var pode_atacar: bool = false
var estado: Estado = Estado.PARADO
var player: CharacterBody3D = null

var _tempo_navegacao: float = 0.0
var _anim_idle: StringName = &""
var _anim_walking: StringName = &""
var _avisou_navegacao: bool = false
var _tempo_diagnostico: float = 0.0
var _situacao_movimento: String = "SEM_ALVO"
var _angulo_rotacao_global: float = 0.0
var _anim_ataque_rapido: StringName = &""
var _duracao_ataque_rapido: float = 0.0
var _tempo_ataque_rapido: float = 0.0
var _velocidade_rapido_em_uso: float = 1.0
var _cooldown_rapido_restante: float = 0.0
var _ataque_rapido_atingiu: bool = false
var _anim_dash_windup: StringName = &""
var _anim_dash_attack: StringName = &""
var _anim_dash_bump: StringName = &""
var _dash_configurado: bool = false
var _velocidade_anim_windup: float = 1.0
var _duracao_anim_bump: float = 0.0
var _cooldown_dash_restante: float = 0.0
var _tempo_dash: float = 0.0
var _direcao_dash: Vector3 = Vector3.FORWARD
var _player_capturado: CharacterBody3D = null
var _hurtbox_player: Area3D = null
var _alinhando_carga: bool = false
var _limite_tempo_carga: float = 0.0
var _avisou_integracao_dash: bool = false
var _anim_grito: StringName = &""
var _duracao_anim_grito: float = 0.0
var _tempo_grito: float = 0.0
var _cooldown_grito_restante: float = 0.0
var _efeito_grito_disparado: bool = false
var _grito_abertura_usado: bool = false
var _grito_apos_dash_falho: bool = false
var _dash_acertou_player: bool = false
var _area_combate_grito: Area3D = null
var _avisou_integracao_grito: bool = false
var _anim_comandar: StringName = &""
var _duracao_anim_comandar: float = 0.0
var _instante_ordem_em_uso: float = 0.0
var _tempo_comandar: float = 0.0
var _cooldown_comandar_restante: float = 0.0
var _tempo_sem_atacar: float = 0.0
var _ordem_comandar_disparada: bool = false
var _avisou_integracao_comandar: bool = false
var _dash_comandar_pendente: bool = false
var _velocidade_dash_em_uso: float = 5.0
var _dano_dash_em_uso: float = 30.0
var _atravessando_inimigos_dash: bool = false
var _arvore_colisoes_dash: SceneTree = null
var _pares_colisao_boss_dash: Array[Dictionary] = []
var _pares_colisao_player_dash: Array[Dictionary] = []
var _corpos_monitorados_dash: Dictionary = {}
var _volumes_sala_dash: Array[Dictionary] = []
var _amostras_boss_dash: Array[Vector3] = []
var _amostras_player_dash: Array[Vector3] = []
var _limite_sala_atingido_boss: bool = false
var _camadas_portas_dash: int = 0
var _mascara_boss_antes_dash: int = 0
var _mascara_player_antes_dash: int = 0
var _mascara_boss_dash_alterada: bool = false
var _mascara_player_dash_alterada: bool = false

const DANO_TEXTO: PackedScene = preload(
	"res://Assets/Scenes/UI/information/retorno/DamageText.tscn"
)

@onready var model: Node3D = $"Carcereiro 2"
@onready var hurtbox: Area3D = $Hurtbox
@onready var detection_area: Area3D = $DetectionArea
@onready var navigation_agent: NavigationAgent3D = $NavigationAgent3D
@onready var ai: Node = $EnemyAI
@onready var forma_ataque_rapido: CollisionShape3D = (
	$Hitbox_QuickSlash/CollisionShape3D
)
@onready var forma_dash: CollisionShape3D = $Hitbox_Dash/CollisionShape3D
@onready var animation_player: AnimationPlayer = (
	find_child("AnimationPlayer", true, false) as AnimationPlayer
)


func _enter_tree() -> void:
	add_to_group(&"audio_carcereiro")


func _ready() -> void:
	vida = vida_max
	_angulo_rotacao_global = global_rotation.y
	# A partir daqui, somente este script decide o movimento do Carcereiro.
	ai.set_physics_process(false)
	ai.set_process(false)
	hurtbox.add_to_group("hurtbox")
	hurtbox.set_meta("owner", self)

	for nome in ["Hitbox_QuickSlash", "Hitbox_Dash", "Hitbox_Desmoralize"]:
		var area: Area3D = get_node(nome) as Area3D
		area.set_meta("owner", self)
		area.collision_layer = 0
		area.collision_mask = 0
		area.set_deferred("monitoring", false)
		area.set_deferred("monitorable", false)

	_configurar_deteccao()
	detection_area.body_entered.connect(_on_detection_area_body_entered)
	navigation_agent.path_desired_distance = 0.35
	navigation_agent.target_desired_distance = distancia_parada
	model.rotation.y = deg_to_rad(ajuste_rotacao_modelo_graus)
	_configurar_animacoes()
	vida_alterada.emit(vida, vida_max)
	if mostrar_debug:
		print("[CARCEREIRO] Pronto | vida=", vida, " | velocidade=", speed)
	_atualizar_audio_idle()


func _configurar_deteccao() -> void:
	# Substitui a forma apenas nesta instancia e evita a escala 2 da area antiga.
	var forma: CylinderShape3D = CylinderShape3D.new()
	forma.radius = alcance_deteccao
	forma.height = 4.0
	var colisao: CollisionShape3D = $DetectionArea/CollisionShape3D
	detection_area.scale = Vector3.ONE
	detection_area.collision_layer = 0
	# A identidade do jogador e filtrada pelos grupos, nao pelo nome do node.
	detection_area.collision_mask = 4294967295
	detection_area.set_deferred("monitoring", true)
	colisao.transform = Transform3D.IDENTITY
	colisao.position.y = 1.5
	colisao.shape = forma


func _configurar_animacoes() -> void:
	if animation_player == null:
		push_warning("Carcereiro: AnimationPlayer nao encontrado dentro do modelo.")
		return
	animation_player.stop()
	# As copias permitem configurar loops sem alterar o recurso GLB compartilhado.
	for nome in animation_player.get_animation_library_list():
		var biblioteca: AnimationLibrary = (
			animation_player.get_animation_library(nome).duplicate(true) as AnimationLibrary
		)
		animation_player.remove_animation_library(nome)
		animation_player.add_animation_library(nome, biblioteca)
	_anim_idle = _encontrar_animacao(animacao_parado, ["idle", "parado"])
	_anim_walking = _encontrar_animacao(animacao_andando, ["walking", "walk", "andando"])
	for nome in [_anim_idle, _anim_walking]:
		if nome != &"":
			animation_player.get_animation(nome).loop_mode = Animation.LOOP_LINEAR
	_configurar_ataque_rapido()
	_configurar_dash()
	_configurar_grito()
	_configurar_comandar()
	animation_player.speed_scale = 1.0
	animation_player.callback_mode_process = (
		AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	)
	if _anim_idle == &"" or _anim_walking == &"":
		push_warning(
			"Carcereiro: ajuste Animacao Parado e Animacao Andando no Inspetor. Disponiveis: "
			+ str(animation_player.get_animation_list())
		)
	if mostrar_debug:
		print("[CARCEREIRO] Animacoes: ", animation_player.get_animation_list())
	_tocar_animacao(_anim_idle)


func _encontrar_animacao(preferida: StringName, alternativas: Array[String]) -> StringName:
	if animation_player.has_animation(preferida):
		return preferida
	for nome in animation_player.get_animation_list():
		var nome_curto: String = String(nome).get_file().to_lower()
		var partes: PackedStringArray = nome_curto.split("|")
		nome_curto = partes[partes.size() - 1]
		if nome_curto == String(preferida).to_lower() or nome_curto in alternativas:
			return StringName(nome)
	return &""


func _physics_process(delta: float) -> void:
	if morto:
		return
	_tempo_navegacao = maxf(0.0, _tempo_navegacao - delta)
	_cooldown_rapido_restante = maxf(0.0, _cooldown_rapido_restante - delta)
	_cooldown_dash_restante = maxf(0.0, _cooldown_dash_restante - delta)
	_cooldown_grito_restante = maxf(0.0, _cooldown_grito_restante - delta)
	_cooldown_comandar_restante = maxf(0.0, _cooldown_comandar_restante - delta)
	if atacando:
		_tempo_sem_atacar = 0.0
	else:
		_tempo_sem_atacar += delta
	pode_atacar = (
		not atacando
		and _anim_ataque_rapido != &""
		and _cooldown_rapido_restante <= 0.0
	)
	_situacao_movimento = "SEM_ALVO"
	_parar_movimento()
	if is_instance_valid(player) and player.get("morto") == true:
		player = null
	if not is_instance_valid(player):
		player = null
		_procurar_player_na_area()
	if atacando:
		_situacao_movimento = str(Estado.keys()[estado])
	elif is_instance_valid(player):
		if _pode_iniciar_comandar():
			_iniciar_comandar()
		elif _pode_iniciar_grito():
			_iniciar_grito()
		elif _pode_iniciar_ataque_rapido():
			_iniciar_ataque_rapido()
		elif _pode_iniciar_dash():
			_iniciar_dash()
		else:
			_processar_perseguicao()
	else:
		estado = Estado.PARADO
	_preparar_movimento_dash()
	_limitar_passo_boss_a_sala(delta)
	if not is_on_floor():
		velocity += get_gravity() * delta
	else:
		velocity.y = -0.1
	var posicao_antes: Vector3 = global_position
	var velocidade_pedida: Vector3 = velocity
	BocalOuro.mover(self)
	var posicao_apos_fisica: Vector3 = global_position
	if estado == Estado.DASH_CORRENDO:
		_tentar_captura_dash()
		if estado == Estado.DASH_CORRENDO and (
			_boss_bateu_na_parede() or _limite_sala_atingido_boss
		):
			_iniciar_dash_bump(false)
	elif estado == Estado.DASH_CARREGANDO:
		_atualizar_player_carregado(delta)
		if estado == Estado.DASH_CARREGANDO and (
			_boss_bateu_na_parede() or _limite_sala_atingido_boss
		):
			# So aplica dano se o corpo do Sonata realmente chegou na parede.
			_iniciar_dash_bump(false)
	var movimento_real: Vector3 = get_real_velocity()
	movimento_real.y = 0.0
	if not atacando:
		if movimento_real.length_squared() > 0.01:
			_tocar_animacao(_anim_walking)
		else:
			_tocar_animacao(_anim_idle)
	if animation_player != null and animation_player.is_playing():
		animation_player.advance(delta)
	# O giro acompanha o alvo a cada passo de fisica, independente dos
	# intervalos do caminho. Aplica depois das animacoes para preservar o giro.
	if is_instance_valid(player) and _deve_acompanhar_player():
		_olhar_na_direcao(player.global_position - global_position, delta)
	elif estado == Estado.DASH_CARREGANDO:
		_olhar_na_direcao(_direcao_dash, delta)
	elif atacando:
		# Durante o corte e a recuperacao, preserva a direcao anunciada.
		global_rotation.y = _angulo_rotacao_global
	if atacando:
		if estado == Estado.ATAQUE_RAPIDO:
			_processar_ataque_rapido(delta)
		elif estado == Estado.GRITO:
			_processar_grito(delta)
		elif estado == Estado.COMANDAR:
			_processar_comandar(delta)
		else:
			_processar_tempo_dash(delta)
	_diagnosticar_movimento(delta, posicao_antes, posicao_apos_fisica, velocidade_pedida)
	_atualizar_audio_idle()


func _processar_perseguicao() -> void:
	var ate_player: Vector3 = player.global_position - global_position
	ate_player.y = 0.0
	var distancia_limite: float = distancia_parada
	if estado == Estado.PARADO:
		distancia_limite += margem_reaproximacao
	if ate_player.length_squared() <= distancia_limite * distancia_limite:
		_situacao_movimento = "PERTO_DO_SONATA"
		estado = Estado.PARADO
		return
	estado = Estado.PERSEGUINDO
	var mapa: RID = navigation_agent.get_navigation_map()
	if not mapa.is_valid():
		_situacao_movimento = "SEM_MAPA_DE_NAVEGACAO"
		return
	if NavigationServer3D.map_get_iteration_id(mapa) == 0:
		_situacao_movimento = "MAPA_NAO_SINCRONIZADO"
		return
	if _tempo_navegacao <= 0.0:
		# A malha pode ficar acima dos pes. O agente mede a distancia em 3D,
		# enquanto o corpo anda apenas em X/Z e segue o chao pela fisica.
		# Compensa a altura para ele reconhecer o primeiro ponto como alcancado.
		var ponto_no_mapa: Vector3 = NavigationServer3D.map_get_closest_point(
			mapa, global_position
		)
		navigation_agent.path_height_offset = ponto_no_mapa.y - global_position.y
		navigation_agent.target_position = player.global_position
		_tempo_navegacao = intervalo_navegacao
	if navigation_agent.is_navigation_finished():
		_situacao_movimento = "CAMINHO_FINALIZADO"
		if not navigation_agent.is_target_reachable() and not _avisou_navegacao:
			_avisou_navegacao = true
			push_warning("Carcereiro: alvo fora do caminho navegavel. Confira a NavigationMesh.")
		return
	var proximo_ponto: Vector3 = navigation_agent.get_next_path_position()
	_avisou_navegacao = false
	var direcao: Vector3 = proximo_ponto - global_position
	direcao.y = 0.0
	if direcao.length_squared() <= 0.0001:
		_situacao_movimento = "SEM_DIRECAO_NO_CAMINHO"
		return
	_situacao_movimento = "SEGUINDO_CAMINHO"
	direcao = direcao.normalized()
	velocity.x = direcao.x * speed
	velocity.z = direcao.z * speed


func _configurar_ataque_rapido() -> void:
	_anim_ataque_rapido = _encontrar_animacao(
		animacao_ataque_rapido, ["quickattack", "quick_attack"]
	)
	if _anim_ataque_rapido == &"":
		push_warning("Carcereiro: QuickAttack nao encontrada. Ajuste Animacao Ataque Rapido.")
		return
	if forma_ataque_rapido == null or forma_ataque_rapido.shape == null:
		push_warning("Carcereiro: Hitbox_QuickSlash precisa de uma CollisionShape3D com forma.")
		_anim_ataque_rapido = &""
		return
	var animacao: Animation = animation_player.get_animation(_anim_ataque_rapido)
	animacao.loop_mode = Animation.LOOP_NONE
	_duracao_ataque_rapido = animacao.length
	if (
		fim_dano_ataque_rapido <= inicio_dano_ataque_rapido
		or _duracao_ataque_rapido <= inicio_dano_ataque_rapido
	):
		push_warning("Carcereiro: confira a duracao de QuickAttack e a janela de dano.")
		_anim_ataque_rapido = &""
		return
	if _duracao_ataque_rapido < fim_dano_ataque_rapido:
		push_warning("Carcereiro: QuickAttack termina antes do fim configurado para o dano.")
	if mostrar_debug:
		print(
			"[CARCEREIRO] Corte Rapido pronto | animacao=", _anim_ataque_rapido,
			" | duracao=", _duracao_ataque_rapido,
			" | janela=", inicio_dano_ataque_rapido, " a ", fim_dano_ataque_rapido,
			" | dano=", dano * multiplicador_ataque_rapido
		)


func _pode_iniciar_ataque_rapido() -> bool:
	if not pode_atacar or not is_instance_valid(player):
		return false
	if not player.has_method("receive_damage"):
		return false
	var direcao: Vector3 = player.global_position - global_position
	direcao.y = 0.0
	if direcao.length_squared() > distancia_ataque_rapido * distancia_ataque_rapido:
		return false
	# Evita iniciar de costas antes de terminar de se virar para o Sonata.
	if direcao.length_squared() > 0.0001:
		var angulo_alvo: float = atan2(direcao.x, direcao.z)
		if absf(angle_difference(_angulo_rotacao_global, angulo_alvo)) > deg_to_rad(35.0):
			return false
	return _linha_livre_ate_player()


func _linha_livre_ate_player(ignorar_inimigos: bool = false) -> bool:
	if not is_instance_valid(player):
		return false
	var consulta: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		global_position + Vector3.UP * 0.8,
		player.global_position + Vector3.UP * 0.8
	)
	consulta.collide_with_areas = false
	var ignorados: Array[RID] = [get_rid()]
	for tentativa in range(64):
		consulta.exclude = ignorados
		var resultado: Dictionary = get_world_3d().direct_space_state.intersect_ray(consulta)
		if resultado.is_empty() or resultado.get("collider") == player:
			return true
		var corpo: CharacterBody3D = resultado.get("collider") as CharacterBody3D
		if ignorar_inimigos and _eh_inimigo_para_passagem_dash(corpo):
			ignorados.append(resultado["rid"])
			continue
		return false
	return false


func _iniciar_ataque_rapido() -> void:
	atacando = true
	pode_atacar = false
	estado = Estado.ATAQUE_RAPIDO
	_situacao_movimento = "CORTE_RAPIDO"
	_tempo_ataque_rapido = 0.0
	_velocidade_rapido_em_uso = maxf(0.1, velocidade_ataque_rapido)
	_ataque_rapido_atingiu = false
	_parar_movimento()
	animation_player.speed_scale = 1.0
	animation_player.play(_anim_ataque_rapido, 0.12, _velocidade_rapido_em_uso)
	animation_player.seek(0.0, true)
	corte_rapido_iniciado.emit()
	if mostrar_debug:
		print("[CARCEREIRO] CORTE RAPIDO | iniciou")


func _processar_ataque_rapido(delta: float) -> void:
	# Guarda o tempo da animacao: dano e direcao acompanham a velocidade do golpe.
	# O cooldown usa o delta normal, em segundos reais, fora deste relogio.
	var tempo_anterior: float = _tempo_ataque_rapido
	_tempo_ataque_rapido = minf(
		_duracao_ataque_rapido, _tempo_ataque_rapido + delta * _velocidade_rapido_em_uso
	)
	# Verifica a intersecao do passo com a janela para nao perder seus limites.
	if (
		not _ataque_rapido_atingiu
		and _tempo_ataque_rapido >= inicio_dano_ataque_rapido
		and tempo_anterior < fim_dano_ataque_rapido
	):
		_verificar_dano_ataque_rapido()
	if _tempo_ataque_rapido >= _duracao_ataque_rapido:
		_finalizar_ataque_rapido()


func _verificar_dano_ataque_rapido() -> void:
	if not is_instance_valid(player) or not _eh_player(player):
		return
	# Usa a forma e a posicao da hitbox existente, sem esperar a atualizacao
	# dos overlaps de uma Area3D ao ativar a curta janela de dano.
	var consulta: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	consulta.shape = forma_ataque_rapido.shape
	consulta.transform = forma_ataque_rapido.global_transform
	consulta.collision_mask = 4294967295
	consulta.collide_with_bodies = true
	consulta.collide_with_areas = false
	consulta.exclude = [get_rid()]
	var contatos: Array[Dictionary] = (
		get_world_3d().direct_space_state.intersect_shape(consulta, 32)
	)
	for contato in contatos:
		if contato.get("collider") != player:
			continue
		if not _linha_livre_ate_player():
			return
		# Marca antes da chamada: receive_damage tambem pode iniciar a morte do player.
		# O proprio Sonata respeita seus i-frames; nao tentamos dano outra vez no golpe.
		_ataque_rapido_atingiu = true
		var dano_final: float = dano * multiplicador_ataque_rapido
		player.call("receive_damage", dano_final)
		if mostrar_debug:
			print(
				"[CARCEREIRO] CORTE RAPIDO | contato | dano enviado=", dano_final,
				" | tempo=", _tempo_ataque_rapido
			)
		return


func _finalizar_ataque_rapido() -> void:
	atacando = false
	# Dois segundos de intervalo depois de terminar toda a animacao.
	_cooldown_rapido_restante = cooldown_ataque_rapido
	_tempo_navegacao = 0.0
	estado = Estado.PARADO
	_tocar_animacao(_anim_idle)
	if mostrar_debug:
		print(
			"[CARCEREIRO] CORTE RAPIDO | terminou | contato=", _ataque_rapido_atingiu,
			" | cooldown=", _cooldown_rapido_restante
		)


func _configurar_dash() -> void:
	_anim_dash_windup = _encontrar_animacao(
		animacao_dash_windup, ["dashwindup", "dash_windup"]
	)
	_anim_dash_attack = _encontrar_animacao(
		animacao_dash_attack, ["dashattack", "dash_attack"]
	)
	_anim_dash_bump = _encontrar_animacao(
		animacao_dash_bump, ["dashbump", "dash_bump"]
	)
	if _anim_dash_windup == &"" or _anim_dash_attack == &"" or _anim_dash_bump == &"":
		push_warning("Carcereiro: confira os nomes DashWindUp, DashAttack e DashBump.")
		return
	if forma_dash == null or forma_dash.shape == null:
		push_warning("Carcereiro: Hitbox_Dash precisa de uma CollisionShape3D com forma.")
		return
	var preparacao: Animation = animation_player.get_animation(_anim_dash_windup)
	var corrida: Animation = animation_player.get_animation(_anim_dash_attack)
	var impacto: Animation = animation_player.get_animation(_anim_dash_bump)
	preparacao.loop_mode = Animation.LOOP_NONE
	corrida.loop_mode = Animation.LOOP_LINEAR
	impacto.loop_mode = Animation.LOOP_NONE
	# Faz o fim da animacao coincidir com os 0.85 s da preparacao.
	_velocidade_anim_windup = preparacao.length / maxf(0.1, duracao_preparacao_dash)
	_duracao_anim_bump = maxf(0.01, impacto.length)
	_dash_configurado = preparacao.length > 0.0 and corrida.length > 0.0
	if mostrar_debug:
		print("[CARCEREIRO] DASH pronto | preparacao=", duracao_preparacao_dash,
			" | velocidade=", velocidade_dash, " | corrida=", duracao_corrida_dash,
			" | dano=", dano * multiplicador_dano_dash)


func _deve_acompanhar_player() -> bool:
	return (
		not atacando
		or estado == Estado.DASH_WINDUP
		or estado == Estado.DASH_CORRENDO
		or estado == Estado.GRITO
		or estado == Estado.COMANDAR
		or (estado == Estado.ATAQUE_RAPIDO
			and _tempo_ataque_rapido < inicio_dano_ataque_rapido)
	)


func _pode_iniciar_dash() -> bool:
	if not _dash_configurado or _cooldown_dash_restante > 0.0:
		return false
	if not is_instance_valid(player):
		return false
	if not player.has_method("carcereiro_capturar") or _hurtbox_player == null:
		if not _avisou_integracao_dash:
			_avisou_integracao_dash = true
			push_warning("Carcereiro: instale o sonata3d-geral.gd atualizado e confira a Hurtbox.")
		return false
	var ate_player: Vector3 = player.global_position - global_position
	ate_player.y = 0.0
	var distancia: float = ate_player.length()
	return (
		distancia >= distancia_minima_dash
		and distancia <= distancia_maxima_dash
		and _linha_livre_ate_player(true)
	)


func _iniciar_dash() -> void:
	_configurar_limites_sala_dash()
	_velocidade_dash_em_uso = velocidade_dash
	_dano_dash_em_uso = dano * multiplicador_dano_dash
	if _dash_comandar_pendente:
		_velocidade_dash_em_uso = velocidade_dash_comandar
		_dano_dash_em_uso = dano_dash_comandar
		_dash_comandar_pendente = false
	_dash_acertou_player = false
	_grito_apos_dash_falho = false
	atacando = true
	pode_atacar = false
	estado = Estado.DASH_WINDUP
	_tempo_dash = 0.0
	_parar_movimento()
	animation_player.speed_scale = 1.0
	animation_player.play(_anim_dash_windup, 0.1, _velocidade_anim_windup)
	animation_player.seek(0.0, true)
	preparacao_dash_iniciada.emit()
	if mostrar_debug:
		print("[CARCEREIRO] DASH | preparacao")


func _iniciar_corrida_dash() -> void:
	if _camadas_portas_dash != 0:
		_mascara_boss_antes_dash = collision_mask
		_mascara_boss_dash_alterada = true
		collision_mask |= _camadas_portas_dash
	_ativar_passagem_por_inimigos_dash()
	estado = Estado.DASH_CORRENDO
	_tempo_dash = 0.0
	# Comeca na direcao atual; durante a corrida acompanha a posicao do Sonata.
	_direcao_dash = Vector3(sin(_angulo_rotacao_global), 0.0, cos(_angulo_rotacao_global))
	animation_player.play(_anim_dash_attack, 0.08, 1.0)
	animation_player.seek(0.0, true)
	if mostrar_debug:
		print("[CARCEREIRO] DASH | corrida | direcao=", _direcao_dash)


func _preparar_movimento_dash() -> void:
	if estado == Estado.DASH_CORRENDO:
		if not is_instance_valid(player) or player.get("morto") == true:
			_finalizar_dash("alvo indisponivel")
			return
		var ate_player: Vector3 = player.global_position - global_position
		ate_player.y = 0.0
		if ate_player.length_squared() > 0.0001:
			_direcao_dash = ate_player.normalized()
		velocity.x = _direcao_dash.x * _velocidade_dash_em_uso
		velocity.z = _direcao_dash.z * _velocidade_dash_em_uso
	elif estado == Estado.DASH_CARREGANDO:
		if (
			not is_instance_valid(_player_capturado)
			or _player_capturado.get("morto") == true
			or not _player_capturado.call("carcereiro_esta_capturado_por", self)
		):
			_finalizar_dash("captura encerrada")
			return
		var ancora: Vector3 = global_position + _direcao_dash * distancia_player_carregado
		var diferenca: Vector3 = ancora - _player_capturado.global_position
		diferenca.y = 0.0
		# Reposiciona o jogador pela fisica antes de correr para a parede escolhida.
		if _alinhando_carga and diferenca.length() > 0.15:
			return
		_alinhando_carga = false
		velocity.x = _direcao_dash.x * _velocidade_dash_em_uso
		velocity.z = _direcao_dash.z * _velocidade_dash_em_uso


func _tentar_captura_dash() -> void:
	if not is_instance_valid(player) or not is_instance_valid(_hurtbox_player):
		return
	if not _ponto_dentro_sala_dash(player.global_position, 0.0):
		return
	var consulta: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	consulta.shape = forma_dash.shape
	consulta.transform = forma_dash.global_transform
	consulta.collision_mask = 4294967295
	consulta.collide_with_areas = true
	consulta.collide_with_bodies = false
	for contato in get_world_3d().direct_space_state.intersect_shape(consulta, 32):
		if contato.get("collider") != _hurtbox_player:
			continue
		if not _linha_livre_ate_player(true):
			return
		if not player.call("carcereiro_capturar", self):
			return
		_player_capturado = player
		_amostras_player_dash = _amostras_corpo_para_sala_dash(_player_capturado)
		if _camadas_portas_dash != 0:
			_mascara_player_antes_dash = _player_capturado.collision_mask
			_mascara_player_dash_alterada = true
			_player_capturado.collision_mask |= _camadas_portas_dash
		_ignorar_inimigos_para_player_carregado()
		estado = Estado.DASH_CARREGANDO
		_tempo_dash = 0.0
		_alinhando_carga = true
		var parede: Dictionary = _encontrar_parede_mais_proxima()
		_limite_tempo_carga = 3.0
		if not parede.is_empty():
			_direcao_dash = parede["direcao"]
			_limite_tempo_carga = (
				float(parede["distancia"]) / maxf(0.1, _velocidade_dash_em_uso) + 3.0
			)
		if mostrar_debug:
			print("[CARCEREIRO] DASH | Sonata agarrado | direcao_parede=", _direcao_dash,
				" | distancia_parede=", parede.get("distancia", -1.0))
		return


func _encontrar_parede_mais_proxima() -> Dictionary:
	var origem: Vector3 = _player_capturado.global_position + Vector3.UP * 0.7
	var melhor: Dictionary = {}
	var menor_distancia: float = INF
	# Consulta o mundo uma unica vez por captura, em volta do jogador.
	for indice in range(48):
		var angulo: float = TAU * float(indice) / 48.0
		var direcao: Vector3 = Vector3(sin(angulo), 0.0, cos(angulo))
		var ignorados: Array[RID] = [get_rid(), _player_capturado.get_rid()]
		# Outros personagens nao contam como parede.
		for tentativa in range(8):
			var raio: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				origem, origem + direcao * alcance_busca_parede,
				camadas_parede_dash | _camadas_portas_dash, ignorados
			)
			var contato: Dictionary = get_world_3d().direct_space_state.intersect_ray(raio)
			if contato.is_empty():
				break
			var corpo: Object = contato.get("collider")
			var normal: Vector3 = contato["normal"]
			if corpo is CharacterBody3D or corpo is RigidBody3D or absf(normal.y) > 0.5:
				ignorados.append(contato["rid"])
				continue
			var ponto: Vector3 = contato["position"]
			# Nao escolhe uma parede da sala vizinha por uma porta aberta.
			if not _ponto_dentro_sala_dash(ponto, -0.4):
				break
			var distancia: float = origem.distance_to(ponto)
			if distancia < menor_distancia:
				menor_distancia = distancia
				melhor = {"direcao": direcao, "distancia": distancia}
			break
	return melhor


func _atualizar_player_carregado(delta: float) -> void:
	if not is_instance_valid(_player_capturado):
		_finalizar_dash("jogador indisponivel")
		return
	var ancora: Vector3 = global_position + _direcao_dash * distancia_player_carregado
	var deslocamento: Vector3 = ancora - _player_capturado.global_position
	deslocamento.y = 0.0
	# Aproxima sem teletransporte e limita a correcao do ponto de transporte.
	var velocidade_carga: float = (
		_velocidade_dash_em_uso if _alinhando_carga else _velocidade_dash_em_uso + 4.0
	)
	deslocamento = deslocamento.limit_length(velocidade_carga * delta)
	var fracao_segura: float = _fracao_movimento_dentro_sala_dash(
		_player_capturado.global_position, deslocamento, _amostras_player_dash
	)
	deslocamento *= fracao_segura
	var colisao: KinematicCollision3D = _player_capturado.call(
		"carcereiro_mover_preso", self, deslocamento
	) as KinematicCollision3D
	if _colisao_e_parede(colisao):
		_iniciar_dash_bump(true)
	elif fracao_segura < 1.0:
		# A saida aberta limita o Dash, mas nao conta como impacto numa parede.
		_iniciar_dash_bump(false)


func _colisao_e_parede(colisao: KinematicCollision3D) -> bool:
	if colisao == null:
		return false
	for indice in range(colisao.get_collision_count()):
		var corpo: Object = colisao.get_collider(indice)
		if corpo is CharacterBody3D or corpo is RigidBody3D:
			continue
		if absf(colisao.get_normal(indice).y) < 0.5:
			return true
	return false


func _boss_bateu_na_parede() -> bool:
	for indice in range(get_slide_collision_count()):
		if _colisao_e_parede(get_slide_collision(indice)):
			return true
	return false


func _iniciar_dash_bump(atingiu_player: bool) -> void:
	if estado == Estado.DASH_BUMP:
		return
	# O limite da sala tambem usa DashBump, mas nao e uma parede real.
	var impacto_na_parede: bool = atingiu_player or _boss_bateu_na_parede()
	estado = Estado.DASH_BUMP
	_tempo_dash = 0.0
	_parar_movimento()
	animation_player.play(_anim_dash_bump, 0.06, 1.0)
	animation_player.seek(0.0, true)
	if impacto_na_parede:
		impacto_dash.emit()
	if atingiu_player and is_instance_valid(_player_capturado):
		_dash_acertou_player = true
		_player_capturado.call(
			"carcereiro_aplicar_lentidao", fator_lentidao_dash, duracao_lentidao_dash
		)
		_player_capturado.call("receive_damage", _dano_dash_em_uso)
	if mostrar_debug:
		print("[CARCEREIRO] DASH | impacto | Sonata na parede=", atingiu_player,
			" | dano=", _dano_dash_em_uso if atingiu_player else 0.0)


func _processar_tempo_dash(delta: float) -> void:
	_tempo_dash += delta
	match estado:
		Estado.DASH_WINDUP:
			if not is_instance_valid(player):
				_finalizar_dash("alvo indisponivel")
			elif _tempo_dash >= duracao_preparacao_dash:
				_iniciar_corrida_dash()
		Estado.DASH_CORRENDO:
			if _tempo_dash >= duracao_corrida_dash:
				_finalizar_dash("corrida sem captura")
		Estado.DASH_CARREGANDO:
			# Evita manter o Sonata preso se algum obstaculo bloquear o trajeto.
			if _tempo_dash >= _limite_tempo_carga:
				_finalizar_dash("trajeto bloqueado ou parede nao encontrada")
		Estado.DASH_BUMP:
			if _tempo_dash >= minf(instante_soltura_dash, _duracao_anim_bump):
				_soltar_player_dash()
			if _tempo_dash >= _duracao_anim_bump:
				_finalizar_dash("impacto concluido")


func _soltar_player_dash() -> void:
	_restaurar_pares_colisao_dash(_pares_colisao_player_dash)
	if is_instance_valid(_player_capturado):
		if _mascara_player_dash_alterada:
			_player_capturado.collision_mask = _mascara_player_antes_dash
		_player_capturado.call("carcereiro_soltar", self)
		if mostrar_debug:
			print("[CARCEREIRO] DASH | Sonata solto")
	_player_capturado = null
	_mascara_player_dash_alterada = false
	_amostras_player_dash.clear()
	_alinhando_carga = false


func _finalizar_dash(motivo: String) -> void:
	_soltar_player_dash()
	_desativar_passagem_por_inimigos_dash()
	_parar_movimento()
	atacando = false
	pode_atacar = false
	estado = Estado.PARADO
	_cooldown_dash_restante = cooldown_dash
	# So pede o grito imediato se ele estiver disponivel; nao guarda uma
	# provocacao antiga para disparar muitos segundos depois.
	_grito_apos_dash_falho = (
		not _dash_acertou_player
		and _cooldown_grito_restante <= 0.0
		and is_instance_valid(player)
		and player.get("morto") != true
	)
	_tempo_navegacao = 0.0
	_tocar_animacao(_anim_idle)
	if mostrar_debug:
		print("[CARCEREIRO] DASH | terminou | ", motivo, " | cooldown=", cooldown_dash)


func _configurar_limites_sala_dash() -> void:
	_volumes_sala_dash.clear()
	_amostras_boss_dash = _amostras_corpo_para_sala_dash(self)
	_amostras_player_dash.clear()
	_limite_sala_atingido_boss = false
	_camadas_portas_dash = 0
	var area: Area3D = _obter_area_sala_grito()
	if manter_dash_na_sala and is_instance_valid(area):
		for dono in area.get_shape_owners():
			var transformacao: Transform3D = (
				area.global_transform * area.shape_owner_get_transform(dono)
			)
			for indice in range(area.shape_owner_get_shape_count(dono)):
				var forma: Shape3D = area.shape_owner_get_shape(dono, indice)
				if not (forma is BoxShape3D or forma is CylinderShape3D
					or forma is SphereShape3D or forma is CapsuleShape3D):
					continue
				_volumes_sala_dash.append({
					"forma": forma, "inversa": transformacao.affine_inverse(),
					"escala_x": maxf(0.001, transformacao.basis.x.length()),
					"escala_z": maxf(0.001, transformacao.basis.z.length())
				})
	var sala: Node = _sala_do_inimigo(self)
	if sala == null and is_instance_valid(area):
		sala = area.get_parent()
	if sala != null:
		# Usa as camadas reais das portas, incluindo cenas com portas fora da 1/2.
		var portas: Node = sala.get_node_or_null("PhysicalDoors/Portas")
		if portas != null:
			for porta in portas.get_children():
				if porta is StaticBody3D:
					_camadas_portas_dash |= (porta as StaticBody3D).collision_layer
		for propriedade in sala.get_property_list():
			if propriedade["name"] in ["north_door", "south_door", "east_door", "west_door"]:
				var porta: StaticBody3D = sala.get(propriedade["name"]) as StaticBody3D
				if is_instance_valid(porta):
					_camadas_portas_dash |= porta.collision_layer


func _amostras_corpo_para_sala_dash(corpo: CharacterBody3D) -> Array[Vector3]:
	var amostras: Array[Vector3] = [Vector3.ZERO]
	for dono in corpo.get_shape_owners():
		if corpo.is_shape_owner_disabled(dono):
			continue
		var transformacao: Transform3D = (
			corpo.global_transform * corpo.shape_owner_get_transform(dono)
		)
		for indice in range(corpo.shape_owner_get_shape_count(dono)):
			var forma: Shape3D = corpo.shape_owner_get_shape(dono, indice)
			var pontos: Array[Vector3] = []
			if forma is BoxShape3D:
				var metade: Vector3 = (forma as BoxShape3D).size * 0.5
				for x in [-metade.x, 0.0, metade.x]:
					for z in [-metade.z, 0.0, metade.z]:
						pontos.append(Vector3(x, 0.0, z))
			elif forma is CapsuleShape3D or forma is CylinderShape3D or forma is SphereShape3D:
				var raio: float = float(forma.get("radius"))
				for passo in range(16):
					var angulo: float = TAU * float(passo) / 16.0
					pontos.append(Vector3(cos(angulo) * raio, 0.0, sin(angulo) * raio))
			for ponto in pontos:
				amostras.append(transformacao * ponto - corpo.global_position)
	return amostras


func _ponto_dentro_sala_dash(posicao: Vector3, margem: float) -> bool:
	if _volumes_sala_dash.is_empty():
		return true
	# CombatArea pode ser uma caixa fina no piso. O limite e horizontal.
	for volume in _volumes_sala_dash:
		var local: Vector3 = (volume["inversa"] as Transform3D) * posicao
		var forma: Shape3D = volume["forma"] as Shape3D
		if forma is BoxShape3D:
			var metade: Vector3 = (forma as BoxShape3D).size * 0.5
			if (absf(local.x) <= metade.x - margem / float(volume["escala_x"])
				and absf(local.z) <= metade.z - margem / float(volume["escala_z"])):
				return true
		else:
			var raio: float = float(forma.get("radius")) - margem / minf(
				float(volume["escala_x"]), float(volume["escala_z"])
			)
			if raio >= 0.0 and Vector2(local.x, local.z).length_squared() <= raio * raio:
				return true
	return false


func _corpo_dentro_sala_dash(
	posicao: Vector3, amostras: Array[Vector3], margem: float
) -> bool:
	for ponto in amostras:
		if not _ponto_dentro_sala_dash(posicao + ponto, margem):
			return false
	return true


func _fracao_movimento_dentro_sala_dash(
	posicao: Vector3, deslocamento: Vector3, amostras: Array[Vector3]
) -> float:
	if _volumes_sala_dash.is_empty() or deslocamento.length_squared() <= 0.00000001:
		return 1.0
	if not _ponto_dentro_sala_dash(posicao, 0.0):
		return 0.0
	var pontos: Array[Vector3] = amostras
	# Permite voltar para dentro se o corpo ja comecou parcialmente sobre a borda.
	if not _corpo_dentro_sala_dash(posicao, pontos, 0.0):
		pontos = [Vector3.ZERO]
	if _corpo_dentro_sala_dash(posicao + deslocamento, pontos, margem_limite_sala_dash):
		return 1.0
	var segura: float = 0.0
	var bloqueada: float = 1.0
	for passo in range(12):
		var tentativa: float = (segura + bloqueada) * 0.5
		if _corpo_dentro_sala_dash(
			posicao + deslocamento * tentativa, pontos, margem_limite_sala_dash
		):
			segura = tentativa
		else:
			bloqueada = tentativa
	return segura


func _limitar_passo_boss_a_sala(delta: float) -> void:
	_limite_sala_atingido_boss = false
	if estado != Estado.DASH_CORRENDO and estado != Estado.DASH_CARREGANDO:
		return
	var deslocamento: Vector3 = Vector3(velocity.x, 0.0, velocity.z) * delta
	var fracao: float = _fracao_movimento_dentro_sala_dash(
		global_position, deslocamento, _amostras_boss_dash
	)
	if estado == Estado.DASH_CARREGANDO and is_instance_valid(_player_capturado):
		# O boss tambem para quando sua ancora alcanca a borda. Isso preserva
		# o espaco entre os corpos e evita empurrar o Sonata para fora ao soltar.
		var ancora: Vector3 = global_position + _direcao_dash * distancia_player_carregado
		fracao = minf(fracao, _fracao_movimento_dentro_sala_dash(
			ancora, deslocamento, _amostras_player_dash
		))
	if fracao < 1.0:
		velocity.x *= fracao
		velocity.z *= fracao
		_limite_sala_atingido_boss = true


func _ativar_passagem_por_inimigos_dash() -> void:
	if _atravessando_inimigos_dash:
		return
	_atravessando_inimigos_dash = true
	_arvore_colisoes_dash = get_tree()
	_arvore_colisoes_dash.node_added.connect(_on_node_adicionado_durante_dash)
	_registrar_inimigos_dash_no_ramo(_arvore_colisoes_dash.root)


func _registrar_inimigos_dash_no_ramo(node: Node) -> void:
	if node is CharacterBody3D:
		_registrar_inimigo_para_passagem_dash(node as CharacterBody3D)
	for filho in node.get_children():
		_registrar_inimigos_dash_no_ramo(filho)


func _on_node_adicionado_durante_dash(node: Node) -> void:
	var corpo: CharacterBody3D = node as CharacterBody3D
	if corpo == null and (node.name == &"EnemyAI" or node.name == &"Hurtbox"):
		corpo = node.get_parent() as CharacterBody3D
	if corpo != null:
		# O sinal chega antes do _ready; o ID tambem permite ignorar nodes ja removidos.
		_registrar_novo_inimigo_dash.call_deferred(corpo.get_instance_id())


func _registrar_novo_inimigo_dash(instance_id: int) -> void:
	if not _atravessando_inimigos_dash:
		return
	var node: Object = instance_from_id(instance_id)
	if node is CharacterBody3D:
		_registrar_inimigo_para_passagem_dash(node as CharacterBody3D)


func _eh_inimigo_para_passagem_dash(corpo: CharacterBody3D) -> bool:
	if (
		not is_instance_valid(corpo) or corpo == self or corpo == player
		or not corpo.is_inside_tree() or corpo.is_queued_for_deletion()
		or corpo.is_in_group("Player3d") or corpo.is_in_group("Player")
	):
		return false
	if corpo.get_world_3d() != get_world_3d():
		return false
	# Reconhece tanto inimigos com EnemyAI quanto os de IA propria.
	var tem_ia: bool = corpo.get_node_or_null("EnemyAI") != null
	var tem_hurtbox: bool = corpo.get_node_or_null("Hurtbox") is Area3D
	return tem_ia or (tem_hurtbox and corpo.has_method("receive_damage"))


func _registrar_inimigo_para_passagem_dash(corpo: CharacterBody3D) -> void:
	if not _eh_inimigo_para_passagem_dash(corpo):
		return
	_adicionar_par_colisao_dash(self, corpo, _pares_colisao_boss_dash)
	if is_instance_valid(_player_capturado):
		_adicionar_par_colisao_dash(_player_capturado, corpo, _pares_colisao_player_dash)


func _ignorar_inimigos_para_player_carregado() -> void:
	for par in _pares_colisao_boss_dash:
		if is_instance_valid(par["b"]):
			var inimigo: PhysicsBody3D = par["b"] as PhysicsBody3D
			_adicionar_par_colisao_dash(
				_player_capturado, inimigo, _pares_colisao_player_dash
			)


func _adicionar_par_colisao_dash(
	a: PhysicsBody3D, b: PhysicsBody3D, pares: Array[Dictionary]
) -> void:
	for par in pares:
		if par["a"] == a and par["b"] == b:
			return
	_monitorar_saida_corpo_dash(a)
	_monitorar_saida_corpo_dash(b)
	var adicionada_a: bool = not a.get_collision_exceptions().has(b)
	var adicionada_b: bool = not b.get_collision_exceptions().has(a)
	if adicionada_a:
		a.add_collision_exception_with(b)
	if adicionada_b:
		b.add_collision_exception_with(a)
	pares.append({"a": a, "b": b, "adicionada_a": adicionada_a, "adicionada_b": adicionada_b})


func _monitorar_saida_corpo_dash(corpo: PhysicsBody3D) -> void:
	if corpo == self or _corpos_monitorados_dash.has(corpo.get_instance_id()):
		return
	var callback: Callable = _on_corpo_saindo_durante_dash.bind(corpo.get_instance_id())
	_corpos_monitorados_dash[corpo.get_instance_id()] = {"corpo": corpo, "callback": callback}
	corpo.tree_exiting.connect(callback, CONNECT_ONE_SHOT)


func _on_corpo_saindo_durante_dash(instance_id: int) -> void:
	var corpo: PhysicsBody3D = instance_from_id(instance_id) as PhysicsBody3D
	if is_instance_valid(corpo):
		# Retira os RIDs antes de o corpo ser destruido pelo servidor de fisica.
		_restaurar_pares_colisao_dash(_pares_colisao_player_dash, corpo)
		_restaurar_pares_colisao_dash(_pares_colisao_boss_dash, corpo)
	_corpos_monitorados_dash.erase(instance_id)


func _restaurar_pares_colisao_dash(
	pares: Array[Dictionary], apenas_corpo: PhysicsBody3D = null
) -> void:
	for indice in range(pares.size() - 1, -1, -1):
		var par: Dictionary = pares[indice]
		if apenas_corpo != null and par["a"] != apenas_corpo and par["b"] != apenas_corpo:
			continue
		pares.remove_at(indice)
		if not is_instance_valid(par["a"]) or not is_instance_valid(par["b"]):
			continue
		var a: PhysicsBody3D = par["a"] as PhysicsBody3D
		var b: PhysicsBody3D = par["b"] as PhysicsBody3D
		# Remove apenas as excecoes criadas por este Dash.
		if par["adicionada_a"]:
			a.remove_collision_exception_with(b)
		if par["adicionada_b"]:
			b.remove_collision_exception_with(a)


func _desativar_passagem_por_inimigos_dash() -> void:
	_atravessando_inimigos_dash = false
	if _mascara_boss_dash_alterada:
		collision_mask = _mascara_boss_antes_dash
	_mascara_boss_dash_alterada = false
	if is_instance_valid(_arvore_colisoes_dash):
		if _arvore_colisoes_dash.node_added.is_connected(_on_node_adicionado_durante_dash):
			_arvore_colisoes_dash.node_added.disconnect(_on_node_adicionado_durante_dash)
	_arvore_colisoes_dash = null
	for registro in _corpos_monitorados_dash.values():
		if is_instance_valid(registro["corpo"]):
			var corpo: PhysicsBody3D = registro["corpo"] as PhysicsBody3D
			var callback: Callable = registro["callback"]
			if corpo.tree_exiting.is_connected(callback):
				corpo.tree_exiting.disconnect(callback)
	_corpos_monitorados_dash.clear()
	_restaurar_pares_colisao_dash(_pares_colisao_player_dash)
	_restaurar_pares_colisao_dash(_pares_colisao_boss_dash)


func _configurar_grito() -> void:
	_anim_grito = _encontrar_animacao(animacao_grito, ["demoralize", "desmoralizar"])
	if _anim_grito == &"":
		push_warning("Carcereiro: Demoralize nao encontrada. Confira Animacao Grito.")
		return
	var animacao: Animation = animation_player.get_animation(_anim_grito)
	animacao.loop_mode = Animation.LOOP_NONE
	if animacao.length < instante_efeito_grito or animacao.length <= 0.0:
		push_warning("Carcereiro: Demoralize precisa durar ate o instante do efeito (1.6 s).")
		_anim_grito = &""
		return
	_duracao_anim_grito = animacao.length
	if mostrar_debug:
		print("[CARCEREIRO] GRITO pronto | efeito=", instante_efeito_grito,
			" | perda_folego=", perda_folego_grito, " | duracao=", duracao_efeitos_grito)


func _obter_area_sala_grito() -> Area3D:
	if is_instance_valid(_area_combate_grito):
		return _area_combate_grito
	if not area_sala_grito.is_empty():
		_area_combate_grito = get_node_or_null(area_sala_grito) as Area3D
		if _area_combate_grito != null:
			return _area_combate_grito
	# Boss instanciado diretamente como filho da sala.
	var ancestral: Node = get_parent()
	while ancestral != null:
		_area_combate_grito = ancestral.get_node_or_null("CombatArea") as Area3D
		if _area_combate_grito != null:
			return _area_combate_grito
		ancestral = ancestral.get_parent()
	# Inimigo criado no mundo e vinculado a sala por EnemyAI.setup_room().
	for propriedade in ai.get_property_list():
		if propriedade["name"] == "current_room":
			var sala: Node = ai.get("current_room") as Node
			if is_instance_valid(sala):
				_area_combate_grito = sala.get_node_or_null("CombatArea") as Area3D
			break
	return _area_combate_grito


func _alvo_na_sala_grito(alvo: Node3D) -> bool:
	if not is_instance_valid(alvo):
		return false
	var area: Area3D = _obter_area_sala_grito()
	if area != null:
		return area.overlaps_body(alvo)
	# Arena sem CombatArea: permite configurar um alcance amplo no Inspetor.
	var diferenca: Vector3 = alvo.global_position - global_position
	if absf(diferenca.y) > 4.0:
		return false
	diferenca.y = 0.0
	return diferenca.length_squared() <= alcance_grito_sem_area * alcance_grito_sem_area


func _pode_iniciar_grito() -> bool:
	if _anim_grito == &"" or _cooldown_grito_restante > 0.0:
		return false
	if not is_instance_valid(player) or not _alvo_na_sala_grito(player):
		return false
	if not player.has_method("carcereiro_receber_grito"):
		if not _avisou_integracao_grito:
			_avisou_integracao_grito = true
			push_warning("Carcereiro: atualize sonata3d-geral.gd para receber o grito.")
		return false
	if (gritar_ao_iniciar_combate and not _grito_abertura_usado) or _grito_apos_dash_falho:
		return true
	var diferenca: Vector3 = player.global_position - global_position
	diferenca.y = 0.0
	return diferenca.length_squared() >= distancia_longa_grito * distancia_longa_grito


func _iniciar_grito() -> void:
	var motivo: String = "distancia longa"
	if gritar_ao_iniciar_combate and not _grito_abertura_usado:
		motivo = "abertura da luta"
	elif _grito_apos_dash_falho:
		motivo = "dash falho"
	atacando = true
	pode_atacar = false
	estado = Estado.GRITO
	_tempo_grito = 0.0
	_efeito_grito_disparado = false
	_grito_abertura_usado = true
	_grito_apos_dash_falho = false
	_parar_movimento()
	animation_player.speed_scale = 1.0
	animation_player.play(_anim_grito, 0.12, 1.0)
	animation_player.seek(0.0, true)
	grito_iniciado.emit()
	if mostrar_debug:
		print("[CARCEREIRO] GRITO | iniciou | ", motivo)


func _processar_grito(delta: float) -> void:
	_tempo_grito = minf(_duracao_anim_grito, _tempo_grito + delta)
	if not _efeito_grito_disparado and _tempo_grito >= instante_efeito_grito:
		_aplicar_efeito_grito()
	if _tempo_grito >= _duracao_anim_grito:
		atacando = false
		pode_atacar = false
		estado = Estado.PARADO
		_cooldown_grito_restante = cooldown_grito
		_tempo_navegacao = 0.0
		_tocar_animacao(_anim_idle)
		if mostrar_debug:
			print("[CARCEREIRO] GRITO | terminou | cooldown=", cooldown_grito)


func _aplicar_efeito_grito() -> void:
	# Hitscan em um unico instante: verifica quem esta na sala AGORA,
	# sem projetil e sem ser bloqueado pelos props internos.
	_efeito_grito_disparado = true
	if (
		not is_instance_valid(player) or player.get("morto") == true
		or not _alvo_na_sala_grito(player)
		or not player.has_method("carcereiro_receber_grito")
	):
		if mostrar_debug:
			print("[CARCEREIRO] GRITO | efeito sem alvo na sala")
		return
	var inimigos_alertados: int = _alertar_inimigos_com_grito(get_tree().root)
	var aplicado: bool = player.call(
		"carcereiro_receber_grito", perda_folego_grito, fator_lentidao_grito, duracao_efeitos_grito
	)
	if mostrar_debug:
		print("[CARCEREIRO] GRITO | efeito | tempo=", _tempo_grito,
			" | aplicado=", aplicado, " | perda_folego=", perda_folego_grito,
			" | inimigos_alertados=", inimigos_alertados)


func _alertar_inimigos_com_grito(node: Node) -> int:
	var alertados: int = 0
	if node is CharacterBody3D:
		var inimigo: CharacterBody3D = node as CharacterBody3D
		if (_eh_inimigo_para_passagem_dash(inimigo) and inimigo.get("morto") != true
			and _carcere_na_mesma_sala(inimigo)):
			# Reutiliza a deteccao normal para configurar tambem a IA propria
			# de cada inimigo, sem exigir sobreposicao com sua DetectionArea.
			if inimigo.has_method("_on_detection_area_body_entered"):
				inimigo.call("_on_detection_area_body_entered", player)
				alertados += 1
			elif inimigo.has_method("_definir_player"):
				inimigo.call("_definir_player", player)
				alertados += 1
			else:
				var inteligencia: Node = inimigo.get_node_or_null("EnemyAI")
				if inteligencia != null and inteligencia.has_method("set_target"):
					for propriedade in inimigo.get_property_list():
						if propriedade["name"] == "player":
							inimigo.set("player", player)
							break
					inteligencia.call("set_target", player)
					alertados += 1
	for filho in node.get_children():
		alertados += _alertar_inimigos_com_grito(filho)
	return alertados


func _configurar_comandar() -> void:
	_anim_comandar = _encontrar_animacao(
		animacao_comandar, ["commandretreat", "command_retreat", "command", "comandar"]
	)
	if _anim_comandar == &"":
		push_warning("Carcereiro: CommandRetreat nao encontrada. Confira Animacao Comandar.")
		return
	var animacao: Animation = animation_player.get_animation(_anim_comandar)
	if animacao.length <= 0.0:
		_anim_comandar = &""
		return
	animacao.loop_mode = Animation.LOOP_NONE
	_duracao_anim_comandar = animacao.length
	_instante_ordem_em_uso = minf(instante_ordem_comandar, _duracao_anim_comandar)
	if mostrar_debug:
		print("[CARCEREIRO] COMANDAR pronto | ordem=", _instante_ordem_em_uso,
			" | cooldown=", cooldown_comandar)


func _sala_do_inimigo(inimigo: Node3D) -> Node:
	var inteligencia: Node = inimigo.get_node_or_null("EnemyAI")
	if inteligencia != null:
		for propriedade in inteligencia.get_property_list():
			if propriedade["name"] == "current_room":
				var sala: Node = inteligencia.get("current_room") as Node
				if is_instance_valid(sala):
					return sala
				break
	var ancestral: Node = inimigo.get_parent()
	while ancestral != null:
		if ancestral.get_node_or_null("CombatArea") is Area3D:
			return ancestral
		ancestral = ancestral.get_parent()
	return null


func _carcere_na_mesma_sala(carcere: CharacterBody3D) -> bool:
	var sala_boss: Node = _sala_do_inimigo(self)
	var sala_carcere: Node = _sala_do_inimigo(carcere)
	if sala_boss != null and sala_carcere != null:
		return sala_boss == sala_carcere
	return _alvo_na_sala_grito(carcere)


func _obter_carceres_para_comandar() -> Array[CharacterBody3D]:
	var carceres: Array[CharacterBody3D] = []
	# audio_carcere permite diagnosticar instancias que ainda usam o script antigo.
	for grupo in ["carceres", "audio_carcere"]:
		for node in get_tree().get_nodes_in_group(grupo):
			if not node is CharacterBody3D or node == self:
				continue
			var carcere: CharacterBody3D = node as CharacterBody3D
			if carcere.is_queued_for_deletion() or carcere.get("morto") == true:
				continue
			if carceres.has(carcere) or not _carcere_na_mesma_sala(carcere):
				continue
			if not carcere.has_method("carcereiro_comandar_recuo"):
				if not _avisou_integracao_comandar:
					_avisou_integracao_comandar = true
					push_warning("Carcereiro: atualize Carcere.gd para receber a ordem de recuo.")
				continue
			carceres.append(carcere)
	return carceres


func _pode_iniciar_comandar() -> bool:
	if _anim_comandar == &"" or _cooldown_comandar_restante > 0.0:
		return false
	if gritar_ao_iniciar_combate and not _grito_abertura_usado and _pode_iniciar_grito():
		return false
	if _tempo_sem_atacar < espera_sem_ataque_comandar:
		return false
	if not is_instance_valid(player) or not _alvo_na_sala_grito(player):
		return false
	# A presenca de aliados na sala, sozinha, nao justifica o recuo.
	# Basta um perto e em combate; a ordem ainda e enviada a todos da sala.
	for carcere in _obter_carceres_para_comandar():
		if not carcere.has_method("carcereiro_esta_pressionando_player"):
			if not _avisou_integracao_comandar:
				_avisou_integracao_comandar = true
				push_warning("Carcereiro: atualize Carcere.gd para verificar a necessidade do recuo.")
			continue
		if carcere.call(
			"carcereiro_esta_pressionando_player", player, distancia_carceres_para_comandar
		):
			return true
	return false


func _iniciar_comandar() -> void:
	atacando = true
	pode_atacar = false
	estado = Estado.COMANDAR
	_tempo_comandar = 0.0
	_tempo_sem_atacar = 0.0
	_ordem_comandar_disparada = false
	_parar_movimento()
	animation_player.speed_scale = 1.0
	animation_player.play(_anim_comandar, 0.12, 1.0)
	animation_player.seek(0.0, true)
	comandar_iniciado.emit()
	if mostrar_debug:
		print("[CARCEREIRO] COMANDAR | iniciou")


func _processar_comandar(delta: float) -> void:
	_tempo_comandar = minf(_duracao_anim_comandar, _tempo_comandar + delta)
	if not _ordem_comandar_disparada and _tempo_comandar >= _instante_ordem_em_uso:
		_emitir_ordem_recuo()
	if _tempo_comandar >= _duracao_anim_comandar:
		atacando = false
		pode_atacar = false
		estado = Estado.PARADO
		_cooldown_comandar_restante = cooldown_comandar
		_tempo_sem_atacar = 0.0
		_tempo_navegacao = 0.0
		_tocar_animacao(_anim_idle)
		if mostrar_debug:
			print("[CARCEREIRO] COMANDAR | terminou | cooldown=", cooldown_comandar)
		# Aproveita a abertura se o Dash ja estava pronto quando a ordem saiu.
		if _dash_comandar_pendente and _pode_iniciar_dash():
			_iniciar_dash()


func _emitir_ordem_recuo() -> void:
	_ordem_comandar_disparada = true
	if (
		not is_instance_valid(player) or player.get("morto") == true
		or not _alvo_na_sala_grito(player)
	):
		return
	var comandados: int = 0
	for carcere in _obter_carceres_para_comandar():
		var recebeu: bool = carcere.call(
			"carcereiro_comandar_recuo", player, distancia_recuo_comandar,
			duracao_recuo_comandar, velocidade_recuo_comandar
		)
		if recebeu:
			comandados += 1
	if (
		comandados > 0 and fortalecer_dash_apos_comandar
		and _dash_configurado and _cooldown_dash_restante <= 0.0
	):
		_dash_comandar_pendente = true
	if mostrar_debug:
		print("[CARCEREIRO] COMANDAR | ordem | tempo=", _tempo_comandar,
			" | carceres=", comandados, " | dash_fortalecido=", _dash_comandar_pendente)


func _exit_tree() -> void:
	_soltar_player_dash()
	_desativar_passagem_por_inimigos_dash()


func _diagnosticar_movimento(
	delta: float,
	antes: Vector3,
	apos_fisica: Vector3,
	velocidade_pedida: Vector3
) -> void:
	if not mostrar_debug or not diagnosticar_movimento:
		return
	_tempo_diagnostico -= delta
	if _tempo_diagnostico > 0.0:
		return
	_tempo_diagnostico = 1.0
	var distancia: float = -1.0
	if is_instance_valid(player):
		var diferenca: Vector3 = player.global_position - global_position
		diferenca.y = 0.0
		distancia = diferenca.length()
	var mapa: RID = navigation_agent.get_navigation_map()
	var iteracao_mapa: int = -1
	var quantidade_regioes: int = 0
	if mapa.is_valid():
		iteracao_mapa = NavigationServer3D.map_get_iteration_id(mapa)
		quantidade_regioes = NavigationServer3D.map_get_regions(mapa).size()
	var caminho_atual: PackedVector3Array = navigation_agent.get_current_navigation_path()
	var indice_atual: int = navigation_agent.get_current_navigation_path_index()
	var diferenca_altura: float = 0.0
	if indice_atual >= 0 and indice_atual < caminho_atual.size():
		diferenca_altura = caminho_atual[indice_atual].y - global_position.y
	print(
		"[CARCEREIRO] MOVIMENTO | ", _situacao_movimento,
		" | distancia=", distancia,
		" | distancia_parada=", distancia_parada,
		" | velocidade_pedida=", velocidade_pedida,
		" | deslocamento_fisico=", apos_fisica - antes,
		" | alteracao_animacao=", global_position - apos_fisica,
		" | posicao=", global_position,
		" | modelo=", model.global_position,
		" | escala_global=", global_basis.get_scale(),
		" | iteracao_mapa=", iteracao_mapa,
		" | regioes_mapa=", quantidade_regioes,
		" | camadas_navegacao=", navigation_agent.navigation_layers,
		" | pontos_caminho=", caminho_atual.size(),
		" | indice_caminho=", indice_atual,
		" | diferenca_altura_caminho=", diferenca_altura,
		" | compensacao_altura=", navigation_agent.path_height_offset,
		" | rotacao_global_graus=", rad_to_deg(global_rotation.y),
		" | rotacao_modelo_graus=", rad_to_deg(model.rotation.y),
		" | no_chao=", is_on_floor()
	)
	for indice in range(get_slide_collision_count()):
		var colisao: KinematicCollision3D = get_slide_collision(indice)
		var corpo: Node = colisao.get_collider() as Node
		var caminho: String = "sem node"
		var camada: int = 0
		if is_instance_valid(corpo):
			caminho = str(corpo.get_path())
			if corpo is CollisionObject3D:
				camada = (corpo as CollisionObject3D).collision_layer
		print(
			"[CARCEREIRO] COLISAO | corpo=", caminho,
			" | camada=", camada,
			" | normal=", colisao.get_normal(),
			" | ponto=", colisao.get_position()
		)


func _olhar_na_direcao(direcao: Vector3, delta: float) -> void:
	direcao.y = 0.0
	if direcao.length_squared() <= 0.0001:
		return
	# A direcao esta no mundo: o angulo tambem precisa ser global, pois a sala
	# pode estar girada. O estado separado evita que a animacao reinicie o giro.
	var angulo_alvo: float = atan2(direcao.x, direcao.z)
	var peso: float = 1.0 - exp(-suavidade_rotacao * delta)
	var angulo_suave: float = lerp_angle(_angulo_rotacao_global, angulo_alvo, peso)
	_angulo_rotacao_global = rotate_toward(
		_angulo_rotacao_global, angulo_suave, deg_to_rad(velocidade_rotacao) * delta
	)
	# Gira a raiz para manter modelo e hitboxes apontados para o mesmo lado.
	global_rotation.y = _angulo_rotacao_global


func _parar_movimento() -> void:
	velocity.x = 0.0
	velocity.z = 0.0


func _eh_player(body: Node3D) -> bool:
	return (
		body is CharacterBody3D
		and (body.is_in_group("Player3d") or body.is_in_group("Player"))
		and body.get("morto") != true
	)


func _on_detection_area_body_entered(body: Node3D) -> void:
	if (
		not morto and not is_instance_valid(player) and _eh_player(body)
		and _alvo_na_sala_grito(body)
	):
		_definir_player(body as CharacterBody3D)


func _procurar_player_na_area() -> void:
	# Tambem cobre o caso de o Sonata ja estar na area quando o boss aparece.
	for body in detection_area.get_overlapping_bodies():
		if _eh_player(body) and _alvo_na_sala_grito(body):
			_definir_player(body as CharacterBody3D)
			return
	# Cobre a sala inteira mesmo se o Sonata comecar alem do sensor de 12 metros.
	for grupo in ["Player3d", "Player"]:
		for body in get_tree().get_nodes_in_group(grupo):
			if body is Node3D and _eh_player(body) and _alvo_na_sala_grito(body):
				_definir_player(body as CharacterBody3D)
				return


func _definir_player(novo_player: CharacterBody3D) -> void:
	player = novo_player
	_angulo_rotacao_global = global_rotation.y
	_hurtbox_player = player.get_node_or_null("Hurtbox") as Area3D
	if not atacando:
		estado = Estado.PERSEGUINDO
	_tempo_navegacao = 0.0
	if mostrar_debug:
		print("[CARCEREIRO] Sonata detectado: ", player.name)


func _tocar_animacao(nome: StringName) -> void:
	if animation_player == null or nome == &"":
		return
	# Nao reinicia a animacao a cada frame.
	if animation_player.current_animation == nome and animation_player.is_playing():
		return
	animation_player.play(nome, 0.12)


func receive_damage(damage: float, attacker = null, _weapon_data = null) -> void:
	if morto or damage <= 0.0:
		return
	if is_instance_valid(attacker) and attacker is CharacterBody3D and _eh_player(attacker):
		if attacker != player:
			_definir_player(attacker as CharacterBody3D)
	vida = maxf(0.0, vida - damage)
	IMPACTO_VISUAL.tocar(self, model)
	_criar_texto_dano(damage)
	vida_alterada.emit(vida, vida_max)
	if mostrar_debug:
		print("[CARCEREIRO] Dano=", damage, " | vida=", vida, "/", vida_max)
	if vida <= 0.0:
		die()


func _criar_texto_dano(dano_recebido: float) -> void:
	var texto = DANO_TEXTO.instantiate()
	get_tree().root.add_child(texto)
	texto.configurar(dano_recebido, self)



func die() -> void:
	if morto:
		return

	_soltar_player_dash()
	_desativar_passagem_por_inimigos_dash()

	morto = true
	IMPACTO_VISUAL.morrer(self, model)
	atacando = false
	pode_atacar = false
	estado = Estado.MORTO
	velocity = Vector3.ZERO

	Global.inimigos_mortos += 1

	# Entregar recompensa
	var recompensa: Node = get_node_or_null("RecompensaInimigo")
	if recompensa != null and recompensa.has_method("entregar_recompensa"):
		recompensa.call("entregar_recompensa")

	# A sala continua sendo avisada pela IA.
	ai.call("notify_room_defeated")
	morreu.emit()
	queue_free()



func _atualizar_audio_idle() -> void:
	var esta_em_idle: bool = (
		not morto and not atacando and is_instance_valid(animation_player)
		and _anim_idle != &"" and animation_player.current_animation == _anim_idle
	)
	if esta_em_idle == _audio_em_idle:
		return
	_audio_em_idle = esta_em_idle
	if esta_em_idle:
		entrou_idle.emit()


func get_carcereiro_audio_snapshot() -> Dictionary:
	if morto or not is_inside_tree() or is_queued_for_deletion():
		return {}
	var acao: StringName = &""
	match estado:
		Estado.ATAQUE_RAPIDO:
			acao = &"quick"
		Estado.DASH_WINDUP:
			acao = &"windup"
		Estado.DASH_BUMP:
			acao = &"bump"
		Estado.GRITO:
			acao = &"scream"
		Estado.COMANDAR:
			acao = &"command"
	var em_dash: bool = estado == Estado.DASH_CORRENDO or estado == Estado.DASH_CARREGANDO
	var movimento_real: Vector3 = get_real_velocity()
	movimento_real.y = 0.0
	return {
		"acao": acao,
		"idle": _audio_em_idle and not atacando,
		"movendo": (estado == Estado.PERSEGUINDO or em_dash) and movimento_real.length_squared() > 0.01,
		"dash": em_dash,
	}
