extends CharacterBody3D

signal dash_iniciado
signal dano_recebido(dano: float)
signal morreu
signal instrumento_trocado(instrumento: StringName)
signal ataque_iniciado(instrumento: StringName)
signal ataque_finalizado
signal ataque_espelhavel(instrumento: StringName, arma: Dictionary, timing: Dictionary)
signal ataque_sem_folego
signal dash_estado_alterado(disponivel: bool)
signal dash_recarga_atualizada(
	tempo_restante: float,
	progresso: float
)
var dash_tempo_total_atual: float = DASH_TEMPO_TOTAL

# ============================================================
# MOVIMENTO
# ============================================================

const WALK_SPEED := 3.0
const RUN_SPEED := 5.0


var speed := WALK_SPEED
var is_sprinting := false
var _cutscene_touro_ativa: bool = false

# Controle temporario usado pelo agarrão do Carcereiro.
var _preso_pelo_carcereiro: bool = false
var _captor_carcereiro: PhysicsBody3D = null
var _excecao_player_adicionada: bool = false
var _excecao_captor_adicionada: bool = false
var _lentidao_carcereiro_restante: float = 0.0
var _fator_lentidao_carcereiro: float = 1.0


# ============================================================
# Esquiva
#=============================================================

const DODGE_SPEED := 12.0
const DODGE_DURATION := 0.25
const DODGE_COOLDOWN: float = ProgressionManager.RECARGA_DASH_BASE
const DASH_TEMPO_TOTAL: float = DODGE_DURATION + DODGE_COOLDOWN
const DashEfeitos = preload("res://Assets/Scripts/Player/dash_efeitos.gd")

@export_group("Rastro do Dash")
@export_range(0.02, 0.25, 0.005) var intervalo_afterimage := 0.045
@export_range(0.05, 0.8, 0.01) var duracao_afterimage := 0.28
@export var cor_afterimage := Color(0.27, 0.55, 0.95, 0.65)
@export_group("")

var _dash_efeitos := DashEfeitos.new()

var dash_recarga_ativa := false
var dash_tempo_restante := 0.0

var direcao_esquiva = ultima_direcao.normalized()
var esquivando := false
var pode_esquivar := true
var invulneravel := false

var _manto_adagas: MantoAdagas

var ultima_direcao := Vector3.ZERO

func esquivar() -> void:
	if morto or _preso_pelo_carcereiro or _cutscene_touro_ativa:
		return
	if esquivando:
		return
	if not pode_esquivar:
		return
	if ultima_direcao == Vector3.ZERO:
		return

	esquivando = true
	invulneravel = true
	pode_esquivar = false
	_manto_adagas.iniciar_dash()

	# ============================================================
	# RECARGA DA ESQUIVA COM MELHORIA DE FINESSE
	# ============================================================

	var cooldown_efetivo: float = ProgressionManager.obter_recarga_dash()

	dash_tempo_total_atual = DODGE_DURATION + cooldown_efetivo

	# Inicia a recarga usando o tempo calculado.
	dash_recarga_ativa = true
	dash_tempo_restante = dash_tempo_total_atual

	dash_estado_alterado.emit(false)
	dash_recarga_atualizada.emit(dash_tempo_restante, 0.0)

	direcao_esquiva = ultima_direcao.normalized()

	print("DIREÇÃO DA ESQUIVA: ", ultima_direcao)
	print("VELOCIDADE DA ESQUIVA: ", DODGE_SPEED)

	_animacao_esquiva()
	_dash_efeitos.iniciar(self, sprite, cor_afterimage, duracao_afterimage)

	velocity.x = direcao_esquiva.x * DODGE_SPEED
	velocity.z = direcao_esquiva.z * DODGE_SPEED

	dash_iniciado.emit()

	# A mesma duração e pausa da esquiva controlam a intangibilidade.
	await get_tree().create_timer(DODGE_DURATION, false).timeout
	_encerrar_esquiva()


func _encerrar_esquiva() -> void:
	_dash_efeitos.encerrar(self)
	esquivando = false
	invulneravel = false

func _animacao_esquiva() -> void:
	if abs(direcao_esquiva.x) > abs(direcao_esquiva.z):
		if direcao_esquiva.x > 0:
			sprite.play("dodge_right")
		else:
			sprite.play("dodge_left")
	else:
		if direcao_esquiva.z <0:
			sprite.play("dodge_up")
		else:
			sprite.play("dodge_down")
# ============================================================
# VIDA
# ============================================================

var morto := false

# ============================================================
# ATAQUE
# ============================================================

var atacando := false
var ataque_em_recarga: bool = false

# ============================================================
# DIREÇÃO
# ============================================================

var olhando_direita := true
var mirando: bool = false

const MiraAutomatica = preload("res://Assets/Scripts/Player/mira_automatica.gd")
@export_group("Mira automática")
@export_range(0.1, 2.0, 0.05) var tempo_mira_manual_mouse: float = 0.8
@export_group("")
var _mira_automatica := MiraAutomatica.new()

# ============================================================
# GRAVIDADE
# ============================================================

var gravity = ProjectSettings.get_setting(
	"physics/3d/default_gravity"
)

# ============================================================
# NODES
# ============================================================

@onready var sprite: AnimatedSprite3D = $AnimatedSprite3D
@onready var _colisao_corpo: CollisionShape3D = $CollisionShape3D
@onready var weapon_point: Node3D = $WeaponPivot
@onready var weapon: Area3D = $WeaponPivot/Weapon
@onready var hitbox: Area3D = $WeaponPivot/Weapon/Hitbox
@onready var arma: Sprite3D = $WeaponPivot/Weapon/Sprite3D
@onready var animacao_atk: AnimatedSprite3D = $WeaponPivot/Weapon/AnimatedSprite3D
@onready var arma_visual: Sprite3D = $ArmaVisual
@onready var posicao_base_arma: Vector3 = $ArmaVisual.position
@onready var pandeiro_hitbox: Area3D = $TambourineAttack
@onready var pandeiro_effect: AnimatedSprite3D = $TambourineAttack/effectTambourine

@onready var colisao_trompete: CollisionShape3D = \
	$WeaponPivot/Weapon/Hitbox/CollisionShape3D

@onready var colisao_pandeiro: CollisionShape3D = \
	$TambourineAttack/hitbox

var raio_original_trompete: float = 0.0
var raio_original_pandeiro: float = 0.0
@onready var escala_original_ataque_trompete: Vector3 = animacao_atk.scale
@onready var escala_original_ataque_pandeiro: Vector3 = pandeiro_effect.scale
@onready var posicao_original_ataque_trompete: Vector3 = animacao_atk.position
@onready var posicao_original_colisao_trompete: Vector3 = colisao_trompete.position



# Sistema de ritmo
@onready var hit_zone = get_tree().get_first_node_in_group("HitZone")

# Camera e perspectiva
@onready var camera: Camera3D = get_viewport().get_camera_3d()

# ============================================================
# SPRITES DA ARMA
# ============================================================

var arma_texturas: Array[Texture2D] = [
	preload("res://Assets/Tilles/Testes/teste de cursor/pixil-frame-0.png")
]

var arma_frame := 0
var acumulador_mouse := 0.0

# Quanto maior, mais movimento do mouse é necessário
# para trocar de sprite.

@export var sensibilidade_arma: float = 30.0

var texturas_armas = {
	"trompete": {
		"cima": preload("res://Assets/Tilles/player/attack/trompete/design-trompete/trompeteCostas.png"),
		"baixo": preload("res://Assets/Tilles/player/attack/trompete/design-trompete/trompeteFrente.png"),
		"direita": preload("res://Assets/Tilles/player/attack/trompete/design-trompete/trompete-direita.png"),
		"esquerda": preload("res://Assets/Tilles/player/attack/trompete/design-trompete/trompete-esquerda.png")
	},
	"violino": {
		"cima": preload("res://Assets/Tilles/player/attack/violino/ViolinoCima.png"),
		"baixo": preload("res://Assets/Tilles/player/attack/violino/ViolinoBaixo.png"),
		"direita": preload("res://Assets/Tilles/player/attack/violino/ViolinoDireita.png"),
		"esquerda": preload("res://Assets/Tilles/player/attack/violino/ViolinoEsquerda.png")
	},
	"pandeiro": {
		"cima": preload("res://Assets/Tilles/player/attack/pandeiro/design_pandeiro/PandeiroCima.png"),
		"baixo": preload("res://Assets/Tilles/player/attack/pandeiro/design_pandeiro/PandeiroBaixo.png"),
		"direita": preload("res://Assets/Tilles/player/attack/pandeiro/design_pandeiro/PandeiroDireita.png"),
		"esquerda": preload("res://Assets/Tilles/player/attack/pandeiro/design_pandeiro/PandeiroEsquerda.png")
	}
}


#=============================================================
# PROCESS
#=============================================================
var tempo_sem_breath: float = 0.0

func _process(_delta):
# Atualiza a recarga do dash.
	if dash_recarga_ativa:
		dash_tempo_restante = maxf(
			dash_tempo_restante - _delta,
			0.0
		)

		var progresso_dash: float = (
			1.0 - dash_tempo_restante
			/ maxf(dash_tempo_total_atual, 0.001)
		)

		dash_recarga_atualizada.emit(
			dash_tempo_restante,
			clampf(progresso_dash, 0.0, 1.0)
		)

		# O dash voltou a ficar disponível.
		if dash_tempo_restante <= 0.0:
			dash_recarga_ativa = false
			pode_esquivar = true
			dash_estado_alterado.emit(true)


	# O rugido da apresentação mantém a penalidade até devolver os
	# controles. A recarga do dash continua normalmente.
	if _cutscene_touro_ativa:
		atualizar_posicao_save()
		return

	# ------------------------------------------------------------
	# REGENERAÇÃO DE FÔLEGO (MUNIÇÃO)
	# ------------------------------------------------------------

	if tempo_sem_breath > 0.0:
		tempo_sem_breath = maxf(
			0.0,
			tempo_sem_breath - _delta
		)
	else:
		# As melhorias reduzem a espera; a taxa de regeneração continua a mesma.
		gain_breath(30.0 * _delta)

	# A regeneração de vida não pertence às três melhorias atuais.
	gain_life(0.0 * _delta)
	_atualizar_mira(_delta)
	atualizar_posicao_save()
	

#=============================================================
# FAZ O PLAYER USAR A TEXTURA CERTA
#=============================================================
var ultima_direcao_sprite: String = "baixo"

func atualizar_sprite_arma(direcao_sprite: String):
	var arma_atual = Global.save_data["weapons"]["ativa"]
	if not texturas_armas.has(arma_atual):
		return
	if not texturas_armas[arma_atual].has(direcao_sprite):
		return
	arma_visual.texture = texturas_armas[arma_atual][direcao_sprite]
	if direcao_sprite == "baixo":
		arma_visual.render_priority = 1
	else:
		arma_visual.render_priority = 0
	arma_visual.position = posicao_base_arma + offsets_arma[arma_atual][direcao_sprite]
	ultima_direcao_sprite = direcao_sprite
# ============================================================
# READY
# ============================================================

func _enter_tree() -> void:
	add_to_group(&"audio_player")


func _ready():
	add_to_group("Player3d")
	_mira_automatica.ultima_direcao_manual = weapon_point.global_transform.basis.z
	SettingsManager.auto_aim_changed.connect(_on_auto_aim_changed)
	_manto_adagas = MantoAdagas.new()
	_manto_adagas.name = "MantoAdagas"
	add_child(_manto_adagas)
	raio_original_trompete = _preparar_colisao_alcance(colisao_trompete)
	raio_original_pandeiro = _preparar_colisao_alcance(colisao_pandeiro)
	_atualizar_alcances_melhoria()
	ProgressionManager.melhoria_categoria_alterada.connect(_ao_melhoria_alterada)
	if OS.is_debug_build():
		var menu_debug: CanvasLayer = preload("res://Assets/Scenes/UI/Debug/MenuDebug.tscn").instantiate()
		add_child(menu_debug)

	# A tela de carregamento inicia a contagem ao liberar a partida.
	Global.contando_tempo = not Global.partida_concluida() and not LoadingScreen.loading_ativo
	
	print("================================")
	print("PLAYER 3D INICIADO")
	print("================================")
	sprite.play("parado")
	
	Global.save_data
	#if arma_texturas.size() > 0:
		#arma.texture = arma_texturas[arma_frame]
	
# ============================================================
# PHYSICS PROCESS
# ============================================================

func _physics_process(delta):
	if _cutscene_touro_ativa:
		# Mantém a gravidade após o teleporte, sem ler movimento ou dash.
		_aplicar_gravidade(delta)
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return
	_atualizar_efeitos_carcereiro(delta)
	if _preso_pelo_carcereiro:
		# O Carcereiro move este corpo com colisao durante o transporte.
		velocity = Vector3.ZERO
		return
	_aplicar_gravidade(delta)
	 
	if esquivando:
		_dash_efeitos.atualizar_colisoes(self)
		velocity = direcao_esquiva * DODGE_SPEED
		velocity.y = -0.1
	else:
		_movimento()
	velocity.x *= _fator_lentidao_carcereiro
	velocity.z *= _fator_lentidao_carcereiro
	var inicio_manto: Transform3D = _colisao_corpo.global_transform
	move_and_slide()
	if esquivando:
		_manto_adagas.aplicar_contatos(self, _colisao_corpo, inicio_manto)
		_dash_efeitos.atualizar_rastro(self, sprite, delta, intervalo_afterimage, cor_afterimage, duracao_afterimage)


# ============================================================
# GRAVIDADE
# ============================================================

func _aplicar_gravidade(delta):
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = -0.1

# ============================================================
# MOVIMENTO
# ============================================================

func _movimento():
	if get_tree().has_group(&"loja_aberta"):
		velocity.x = 0.0
		velocity.z = 0.0
		_animacao_movimento(Vector3.ZERO)
		return

	if SettingsManager.toggle_sprint:
		if Input.is_action_just_pressed("run"):
			is_sprinting = !is_sprinting
	else:
		is_sprinting = Input.is_action_pressed("run")

	speed = RUN_SPEED if is_sprinting else WALK_SPEED

	# Preserva a intensidade do analógico e normaliza somente diagonais
	# acima do limite. Teclado e direcional mantêm a velocidade integral.
	var eixo := Input.get_vector("move_left", "move_right", "move_top", "move_down")
	var dir := Vector3(eixo.x, 0.0, eixo.y)
	
	if dir != Vector3.ZERO:
		ultima_direcao = dir

	# Movimento horizontal
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed

	_animacao_movimento(dir)

# ============================================================
# ANIMAÇÃO
# ============================================================

func _animacao_movimento(dir: Vector3):
	# DIREITA
	if dir.x > 0 and absf(dir.x) >= absf(dir.z):
		olhando_direita = true
		sprite.play("right_walk")
		atualizar_sprite_arma("direita")
		arma.visible = true
	# ESQUERDA
	elif dir.x < 0 and absf(dir.x) >= absf(dir.z):
		olhando_direita = false
		sprite.play("left_walk")
		atualizar_sprite_arma("esquerda")
		arma.visible = true
	# CIMA
	elif dir.z < 0:
		sprite.play("up_walk")
		atualizar_sprite_arma("cima")
	# BAIXO
	elif dir.z > 0:
		sprite.play("down_walk")
		atualizar_sprite_arma("baixo")
	# PARADO
	else:
		sprite.play("parado")
		atualizar_sprite_arma("baixo")

# ============================================================
# INPUT
# ============================================================

func _input(event):
	if morto or _preso_pelo_carcereiro or _cutscene_touro_ativa or SettingsManager.remapping_active or get_tree().has_group(&"loja_aberta"):
		return
	if SettingsManager.action_pressed_once(event, &"dodge"):
		esquivar()
		return
	if SettingsManager.action_pressed_once(event, &"change_weapon"):
		trocar_arma()
		return
	if SettingsManager.action_pressed_once(event, &"attack_unico"):
		atacar()
		#if Global.save_data["weapons"]["ativa"] == "trompete":
			#animacao_atk.play("atacando")
		#return

	if event is InputEventMouseMotion:
		_atualizar_arma_mouse(event)

# ============================================================
# ARMA GIRANDO COM O MOUSE
# ============================================================

func _atualizar_arma_mouse(event: InputEventMouseMotion):
	# Ignora eventos sem deslocamento para não interromper a mira automática.
	if SettingsManager.auto_aim and event.relative.length_squared() < 1.0:
		return

	var mouse_position: Vector2 = get_viewport().get_mouse_position()

	var camera: Camera3D = get_viewport().get_camera_3d()

	if camera == null:
		return

	var ray_origin: Vector3 = camera.project_ray_origin(mouse_position)
	var ray_direction: Vector3 = camera.project_ray_normal(mouse_position)

	# Plano horizontal na altura do player
	var plano := Plane(Vector3.UP, global_position.y)

	# Pega diretamente a posição do mouse no mundo
	var mouse_world: Variant = plano.intersects_ray(
		ray_origin,
		ray_direction
	)

	if mouse_world == null:
		return

	var mouse_pos: Vector3 = mouse_world

	# Calcula a direção do player até o mouse
	var direcao: Vector3 = mouse_pos - global_position

	direcao.y = 0.0

	if direcao.length_squared() < 0.001:
		return

	direcao = direcao.normalized()
	_mira_automatica.registrar_mouse(direcao, tempo_mira_manual_mouse)
	_atualizar_direcao_arma(direcao)

var offsets_arma = {
	"trompete": {
		"cima": Vector3(0.0, 0.15, -0.15),
		"baixo": Vector3(0.0, 0.0, 0.10),
		"esquerda": Vector3(-0.50, 0.10, 0.0),
		"direita": Vector3(0.50, 0.10, 0.0)
	},
	"violino": {
		"cima": Vector3(0.0, 0.1, -0.15),
		"baixo": Vector3(0.0, 0.0, 0.15),
		"esquerda": Vector3(-0.50, 0.0, 0.10),
		"direita": Vector3(0.50, 0.0, 0.10)
	},
	"pandeiro": {
		"cima": Vector3(0.0, 0.15, -0.15),
		"baixo": Vector3(0.0, -0.1, 0.2),
		"esquerda": Vector3(-0.40, -0.1, 0.05),
		"direita": Vector3(0.40, -0.1, 0.05)
	}
}

	# ========================================================
	# FAZ O WEAPON PIVOT APONTAR PARA O MOUSE
	# ========================================================


func _direcao_analogico() -> Vector3:
	var analogico := Vector2.ZERO
	for dispositivo in Input.get_connected_joypads():
		var eixo := Vector2(
			Input.get_joy_axis(dispositivo, JOY_AXIS_RIGHT_X),
			Input.get_joy_axis(dispositivo, JOY_AXIS_RIGHT_Y)
		)
		if eixo.length_squared() > analogico.length_squared():
			analogico = eixo
	if analogico.length_squared() < 0.04:
		return Vector3.ZERO
	analogico = analogico.normalized()
	return Vector3(analogico.x, 0.0, analogico.y)


func _atualizar_mira(delta: float) -> void:
	if morto or _preso_pelo_carcereiro or _cutscene_touro_ativa:
		return
	var direcao := _mira_automatica.resolver_direcao(
		self, delta, _direcao_analogico(), SettingsManager.auto_aim
	)
	if direcao.length_squared() > 0.0001:
		_atualizar_direcao_arma(direcao)


func _on_auto_aim_changed(enabled: bool) -> void:
	_mira_automatica.tempo_mouse_restante = 0.0
	if not enabled and not morto and not _preso_pelo_carcereiro and not _cutscene_touro_ativa:
		_atualizar_direcao_arma(_mira_automatica.ultima_direcao_manual)

#=============================================================
# DIREÇÃO DA ARMA PARA O CONTROLE
#=============================================================


func _atualizar_direcao_arma(direcao: Vector3):
	# ========================================================
	# CALCULA O ÂNGULO DA DIREÇÃO DA MIRA
	# ========================================================

	var direcao_local := global_transform.basis.inverse() * direcao
	var angulo: float = atan2(
		direcao_local.x,
		direcao_local.z
	)

	# ========================================================
	# ROTACIONA O PIVÔ DA ARMA AO REDOR DO PLAYER
	# ========================================================

	weapon_point.rotation.y = +angulo
# ============================================================
# MUDAR A ARMA
#=============================================================

var armas_disponiveis: Array[String] = [
	"trompete",
	"pandeiro",
	"violino"
]

var indice_arma := 0

func trocar_arma():
	if _cutscene_touro_ativa:
		return
	var arma_anterior: String = Global.save_data["weapons"]["ativa"]
	indice_arma += 1
	if indice_arma >= armas_disponiveis.size():  
		indice_arma = 0
	Global.save_data["weapons"]["ativa"] = armas_disponiveis[indice_arma]
	print("Arma atual: ", Global.save_data["weapons"]["ativa"])
	atualizar_sprite_arma(ultima_direcao_sprite)
	var arma_atual: String = Global.save_data["weapons"]["ativa"]
	if arma_atual != arma_anterior:
		instrumento_trocado.emit(StringName(arma_atual))

# ============================================================
# PROJÉTÉIS
# ============================================================

const VIOLIN_PROJECTILE = preload("res://Assets/Scenes/Player/Violin_Projectile.tscn")
@export_range(0.0, 1.0, 0.05) var distancia_spawn_violino: float = 0.15

func disparar_violino(
	weapon_data: Dictionary,
	timing: Dictionary
	) -> void:
		
	print("VIOLINO QUE DEVERIA SER O ATUAL: ", Global.save_data["weapons"]["violino"]["projetil"])
	print("DADOS DO VIOLINO: ", weapon_data["projetil"])
	var projetil = VIOLIN_PROJECTILE.instantiate()
	var direcao = weapon_point.global_transform.basis.z
	direcao.y = 0.0
	direcao = direcao.normalized()
	projetil.direcao = direcao
	projetil.velocidade = weapon_data["projetil"]["velocidade"]
	projetil.alcance = float(weapon_data["projetil"]["alcance"]) + ProgressionManager.obter_bonus_categoria("finesse", "alcance")
	projetil.dano = CombatManager._calcular_dano(weapon_data, timing)
	projetil.atacante = self
	projetil.weapon_data = weapon_data
	projetil.configurar_resina(InventarioManager.obter_efeito_resina())
	get_tree().current_scene.add_child(projetil)
	projetil.global_position = global_position + direcao * distancia_spawn_violino + Vector3(0.0, 0.6, 0.0)
	projetil.orientar_sprite()

# ============================================================
# ATAQUE
# ============================================================

func atacar() -> void:
	if morto or _preso_pelo_carcereiro or _cutscene_touro_ativa or atacando or ataque_em_recarga:
		return
	if not is_instance_valid(hit_zone):
		return
	if Global.save_data["player"]["municao"]["atual"] <= 0:
		ataque_sem_folego.emit()
		return

	var arma_atual: String = Global.save_data["weapons"]["ativa"]
	var weapon_data: Dictionary = Global.save_data["weapons"][arma_atual]
	# Aplica a direção atual antes de criar o projétil ou consultar a hitbox.
	_atualizar_mira(0.0)

	# A recarga dura 1,5 vez o intervalo do Timer que cria as notas.
	# 1,5 segundo é a alternativa para o Wait Time atual de 1.0.
	var intervalo_ataque: float = 1.5
	var timer_notas: Timer = hit_zone.get_node_or_null("SpawnTimer") as Timer
	if is_instance_valid(timer_notas):
		intervalo_ataque = maxf(0.01, timer_notas.wait_time * 0.5)

	# Trava antes de avaliar o ritmo, pois verificar_timing() consome notas
	# e emite sinais. Nenhuma dessas ações ocorre nos cliques bloqueados.
	ataque_em_recarga = true
	atacando = true
	var timing: Dictionary = hit_zone.verificar_timing(StringName(arma_atual))
	ataque_iniciado.emit(StringName(arma_atual))

	if timing["resultado"] == "miss":
		lose_breath(10)
		tempo_sem_breath = maxf(tempo_sem_breath, ProgressionManager.obter_espera_folego())

	match arma_atual:
		"trompete":
			CombatManager.attack(self, hitbox, weapon_data, timing, SettingsManager.auto_aim)
			animacao_atk.play("atacando")
		"pandeiro":
			CombatManager.attack(self, pandeiro_hitbox, weapon_data, timing)
			pandeiro_effect.stop()
			pandeiro_effect.set_frame_and_progress(0, 0.0)
			pandeiro_effect.play("atacando")
			ParcheAltaQualidade.agendar(self, pandeiro_hitbox, pandeiro_effect, weapon_data, timing)
		"violino":
			disparar_violino(weapon_data, timing)

	ataque_espelhavel.emit(StringName(arma_atual), weapon_data, timing)
	atacando = false
	ataque_finalizado.emit()

	# process_always = false: o tempo da recarga também para no menu de pausa.
	await get_tree().create_timer(intervalo_ataque, false).timeout
	ataque_em_recarga = false

# ============================================================
# RECEBER DANO
# ============================================================

func receive_damage(dano):
	if morto or _cutscene_touro_ativa or Global.partida_concluida():
		return
	if invulneravel:
		return
	Global.save_data.player.vida.atual -= dano
	if dano > 0:
		dano_recebido.emit(dano)
	if Global.save_data.player.vida.atual <= 0:
		die()

# ============================================================
# MORTE
# ============================================================

func die():
	if morto or Global.partida_concluida():
		return

	carcereiro_soltar()
	if esquivando:
		_encerrar_esquiva()
	morto = true

	Global.contando_tempo = false
	morreu.emit()

	# Encerra a partida e tenta excluir o save atual.
	var partida_encerrada: bool = (
		SaveManager.encerrar_partida_por_morte()
	)

	# Limpa dinheiro, XP e nível da memória.
	ProgressionManager.resetar_progressao_partida()

	if not partida_encerrada:
		push_warning(
			"Player: não foi possível excluir o save da partida."
		)

	# Abre a tela de morte.
	get_tree().change_scene_to_file(
		"res://Assets/Scenes/UI/hud/tela_de_morte.tscn"
	)


# ============================================================
# PERDER FÔLEGO
# ============================================================

func lose_breath(valor):
	Global.save_data["player"]["municao"]["atual"] = clamp(
		Global.save_data["player"]["municao"]["atual"] - valor,
		0,
		Global.save_data["player"]["municao"]["max"]
	)

# ============================================================
# GANHAR FÔLEGO
# ============================================================

func gain_breath(valor):
	# O bloqueio vale tambem para recuperacoes chamadas por outros sistemas.
	if tempo_sem_breath > 0.0:
		return
	Global.save_data["player"]["municao"]["atual"] = clamp(
		Global.save_data["player"]["municao"]["atual"] + valor,
		5,
		Global.save_data["player"]["municao"]["max"]
	)


#=============================================================
# GANHAR VIDA
#=============================================================

func gain_life(valor):
	if morto:
		return
	InventarioManager.curar_jogador(float(valor))

#=============================================================
# SAVE DE POSIÇÂO
#=============================================================


# ============================================================
# SALVAR POSIÇÃO DO JOGADOR
# ============================================================

func atualizar_posicao_save() -> void:
	# Mantem a ultima posicao apoiada no chao durante quedas ou spawns.
	if morto or not is_on_floor():
		return

	var posicao: Vector3 = global_position
	if not posicao.is_finite():
		return

	Global.save_data["run"]["andar"]["posicao"] = {
		"x": posicao.x,
		"y": posicao.y,
		"z": posicao.z
	}


# ============================================================
# AGARRAO E LENTIDAO DO CARCEREIRO
# ============================================================

## Bloqueio exclusivo da apresentação da arena, sem pausar a árvore.
func definir_cutscene_touro_ativa(ativa: bool) -> void:
	if _cutscene_touro_ativa == ativa:
		return
	_cutscene_touro_ativa = ativa
	velocity.x = 0.0
	velocity.z = 0.0
	if ativa:
		if esquivando:
			_encerrar_esquiva()
		if _preso_pelo_carcereiro:
			carcereiro_soltar()
		is_sprinting = false
		_animacao_movimento(Vector3.ZERO)


func carcereiro_capturar(captor: PhysicsBody3D) -> bool:
	if morto or invulneravel or esquivando or _preso_pelo_carcereiro or _cutscene_touro_ativa:
		return false
	if not is_instance_valid(captor):
		return false
	_presopelo_carcereiro_iniciar(captor)
	return true


func _presopelo_carcereiro_iniciar(captor: PhysicsBody3D) -> void:
	_captor_carcereiro = captor
	_preso_pelo_carcereiro = true
	velocity = Vector3.ZERO
	# Somente a colisao entre os dois corpos e ignorada. As paredes continuam ativas.
	_excecao_player_adicionada = not get_collision_exceptions().has(captor)
	_excecao_captor_adicionada = not captor.get_collision_exceptions().has(self)
	if _excecao_player_adicionada:
		add_collision_exception_with(captor)
	if _excecao_captor_adicionada:
		captor.add_collision_exception_with(self)
	sprite.play("parado")


func carcereiro_esta_capturado_por(captor: PhysicsBody3D) -> bool:
	return (
		_preso_pelo_carcereiro
		and is_instance_valid(_captor_carcereiro)
		and _captor_carcereiro == captor
	)


func carcereiro_mover_preso(
	captor: PhysicsBody3D, deslocamento: Vector3
	) -> KinematicCollision3D:
	if not carcereiro_esta_capturado_por(captor) or morto:
		return null
	# O movimento e varrido pela fisica; nao teletransporta o jogador pela parede.
	return move_and_collide(deslocamento, false, 0.001, false, 4)


func carcereiro_soltar(captor: PhysicsBody3D = null) -> void:
	if captor != null and _captor_carcereiro != captor:
		return
	if is_instance_valid(_captor_carcereiro):
		if _excecao_player_adicionada:
			remove_collision_exception_with(_captor_carcereiro)
		if _excecao_captor_adicionada:
			_captor_carcereiro.remove_collision_exception_with(self)
	_preso_pelo_carcereiro = false
	_captor_carcereiro = null
	_excecao_player_adicionada = false
	_excecao_captor_adicionada = false
	velocity = Vector3.ZERO


func carcereiro_aplicar_lentidao(fator: float, duracao: float) -> void:
	if morto or duracao <= 0.0:
		return
	_fator_lentidao_carcereiro = minf(
		_fator_lentidao_carcereiro, clampf(fator, 0.0, 1.0)
	)
	_lentidao_carcereiro_restante = maxf(_lentidao_carcereiro_restante, duracao)


func carcereiro_receber_grito(perda_folego: float, fator: float, duracao: float) -> bool:
	if morto or invulneravel:
		return false
	lose_breath(maxf(0.0, perda_folego))
	carcereiro_aplicar_lentidao(fator, duracao)
	tempo_sem_breath = maxf(tempo_sem_breath, duracao)
	return true


func _atualizar_efeitos_carcereiro(delta: float) -> void:
	_lentidao_carcereiro_restante = maxf(0.0, _lentidao_carcereiro_restante - delta)
	if _lentidao_carcereiro_restante <= 0.0:
		_fator_lentidao_carcereiro = 1.0
	if _preso_pelo_carcereiro and (
		not is_instance_valid(_captor_carcereiro)
		or not _captor_carcereiro.is_inside_tree()
	):
		carcereiro_soltar()


func _exit_tree() -> void:
	_dash_efeitos.encerrar(self)
	carcereiro_soltar()

# ============================================================
# MELHORIAS - ALCANCE POR CATEGORIA
# ============================================================

func _preparar_colisao_alcance(colisao: CollisionShape3D) -> float:
	if not is_instance_valid(colisao) or not colisao.shape is SphereShape3D:
		return 0.0
	# Cada player mantém sua própria forma, sem alterar o recurso da cena.
	colisao.shape = colisao.shape.duplicate()
	return (colisao.shape as SphereShape3D).radius


func _atualizar_alcances_melhoria() -> void:
	_aplicar_alcance(colisao_trompete, raio_original_trompete, "folego", animacao_atk, escala_original_ataque_trompete)
	_aplicar_alcance(colisao_pandeiro, raio_original_pandeiro, "ritmo", pandeiro_effect, escala_original_ataque_pandeiro)
	_atualizar_origem_trompete()


func _atualizar_origem_trompete() -> void:
	# O raio cresce para a frente, mantendo a borda próxima do ataque no lugar.
	# Usa a direção do pivô e converte o deslocamento para o pai de cada nó.
	var bonus: float = ProgressionManager.obter_bonus_categoria("folego", "alcance")
	var deslocamento: Vector3 = weapon_point.global_basis.z.normalized() * bonus
	var pai_visual: Node3D = animacao_atk.get_parent() as Node3D
	var pai_colisao: Node3D = colisao_trompete.get_parent() as Node3D
	animacao_atk.position = posicao_original_ataque_trompete + pai_visual.global_basis.inverse() * deslocamento
	colisao_trompete.position = posicao_original_colisao_trompete + pai_colisao.global_basis.inverse() * deslocamento


func _aplicar_alcance(colisao: CollisionShape3D, raio_original: float, categoria: String, visual: Node3D, escala_original: Vector3) -> void:
	if not is_instance_valid(colisao) or not colisao.shape is SphereShape3D:
		return
	var bonus: float = ProgressionManager.obter_bonus_categoria(categoria, "alcance")
	# Compensa a escala da colisão: +0,03 significa +0,03 no mundo.
	var escala: Vector3 = colisao.global_basis.get_scale().abs()
	var fator: float = maxf(maxf(escala.x, escala.z), 0.001)
	var raio: float = raio_original + bonus / fator
	(colisao.shape as SphereShape3D).radius = raio
	if is_instance_valid(visual) and raio_original > 0.0:
		# Parte da escala da cena em cada atualização, sem acumular o aumento.
		# Parche e Espelhos copiam este visual já ajustado ao alcance do ataque.
		visual.scale = escala_original * (raio / raio_original)


func _ao_melhoria_alterada(_categoria: String, _nivel: int) -> void:
	_atualizar_alcances_melhoria()
