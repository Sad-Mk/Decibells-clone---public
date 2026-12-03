class_name Room
extends Node3D

signal abertura_iniciada
signal fechamento_iniciado
signal jogador_entrou_sala
signal combate_encerrado

# O estado inicial nao produz som; os eventos representam mudancas da sala.
var _door_state_initialized: bool = false
var _doors_locked: bool = false
var _door_visual_locked: bool = false


# =============================================================
# DIREÇÕES E CONEXÕES
# =============================================================

enum DoorDirection {
	NORTH = 1,
	SOUTH = 2,
	EAST = 4,
	WEST = 8
}

@export_flags(
	"North:1",
	"South:2",
	"East:4",
	"West:8"
)
var connections: int = 0


# ============================================================
# INTERAÇÃO COM A MESA DE MELHORIAS
# ============================================================

@onready var area_interacao_melhorias: Area3D = (
	get_node_or_null("MesaMelhorias/AreaInteracao") as Area3D
)

@onready var popup_melhorias: Node = (
	get_node_or_null("UpgradePopup")
)

@onready var indicador_interacao_melhorias: Label3D = (
	get_node_or_null(
		"MesaMelhorias/IndicadorInteracao"
	) as Label3D
)

var jogador_perto_mesa_melhorias: bool = false




# =============================================================
# ESTADO DA SALA
# =============================================================

enum RoomState {
	INACTIVE,
	ACTIVE,
	CLEARED
}

var state: RoomState = RoomState.INACTIVE
var enemies_alive: int = 0
var _pending_combat_player: Node3D = null
var onda_atual: int = 0
var _spawn_onda_em_andamento: bool = false
var _aguardando_proxima_onda: bool = false

# Progresso persistente da sala atual.
var room_id: int = -1
var explored: bool = false
var world_generator: Node = null

# =============================================================
# PERSISTÊNCIA DO PROGRESSO DA SALA
# =============================================================

func configurar_persistencia(owner: Node, id: int) -> void:
	world_generator = owner
	room_id = id

func marcar_explorada() -> void:
	if explored:
		return

	explored = true
	_salvar_progresso()

func aplicar_progresso_salvo(
	explorada_salva: bool,
	limpa_salva: bool
	) -> void:
	explored = explorada_salva or limpa_salva

	if limpa_salva:
		state = RoomState.CLEARED
		enemies_alive = 0
		unlock_doors()

func is_cleared() -> bool:
	return state == RoomState.CLEARED

func get_music_profile() -> StringName:
	if is_cleared():
		return &"standard"
	return get_room_audio_kind()

func get_room_audio_kind() -> StringName:
	# O arquivo identifica a sala mesmo quando o no raiz tem outro nome.
	var scene_name: String = scene_file_path.get_file().get_basename().to_upper()
	match scene_name:
		"BOSS-ROOM":
			return &"boss"
		"PBR-EW", "PBR-NS":
			return &"carcereiro"
	return &"standard"

func _salvar_progresso() -> void:
	if world_generator == null or room_id < 0:
		return

	if world_generator.has_method("salvar_progresso_sala"):
		world_generator.call(
			"salvar_progresso_sala",
			room_id,
			explored,
			state == RoomState.CLEARED
		)


# =============================================================
# CONFIGURAÇÕES DE COMBATE
# =============================================================

@export_category("Combat")

@export var combat_room: bool = true
@export var auto_start_combat: bool = true
@export var victory_scene: PackedScene
var _vitoria_registrada: bool = false

@export_category("Ondas de combate")
## Ative depois de configurar Cenas Por Onda nos EnemySpawnPredefinido.
## Desativado mantém os spawns e o combate original de uma única onda.
@export var usar_ondas: bool = false
## Cada posição de Cenas Por Onda representa uma onda (a partir do elemento 0).
@export_range(1, 20, 1) var quantidade_ondas: int = 3
## Intervalo após derrotar todos os inimigos da onda atual.
@export_range(0.0, 10.0, 0.1) var intervalo_entre_ondas: float = 1.0

@export_category("Teletransporte do Boss")

@export var is_boss_link: bool = false
@export var boss_scene: PackedScene
@export var boss_arena_position: Vector3 = Vector3(200, 0, 0)

var boss_arena_instance: Node3D = null
var boss_teleporting: bool = false

@onready var boss_teleport_area: Area3D = \
	get_node_or_null("TeleporteArea") as Area3D



@export_category("Portas")

## Atraso da animação e do spawn após bloquear fisicamente as portas.
@export_range(0.0, 5.0, 0.1)
var door_close_delay: float = 0.2

# =============================================================
# REFERÊNCIAS DA CENA
# =============================================================

@onready var player_spawn: Marker3D = \
	get_node_or_null("SpawnPoints/PlayerSpawn") as Marker3D

@onready var enemy_spawns: Node3D = \
	get_node_or_null("SpawnPoints/EnemySpawns") as Node3D

@onready var doors: Node3D = \
	get_node_or_null("Doors") as Node3D

@onready var camera_anchor: Marker3D = \
	get_node_or_null("CameraAnchor") as Marker3D

@onready var room_camera: Camera3D = \
	get_node_or_null("CameraAnchor/Camera3D") as Camera3D

@onready var combat_area: Area3D = \
	get_node_or_null("CombatArea") as Area3D

@onready var area_light_3d: AreaLight3D = \
	get_node_or_null("Lights/AreaLight3D") as AreaLight3D

@onready var area_light_3d_2: AreaLight3D = \
	get_node_or_null("Lights/AreaLight3D2") as AreaLight3D

var _door_animation_players: Array[AnimationPlayer] = []



# =============================================================
# PORTAS FÍSICAS
# Cada direção é um StaticBody3D com CollisionShape3D filho.
# =============================================================

@onready var north_door: StaticBody3D = \
	get_node_or_null("PhysicalDoors/Portas/North") as StaticBody3D

@onready var south_door: StaticBody3D = \
	get_node_or_null("PhysicalDoors/Portas/South") as StaticBody3D

@onready var east_door: StaticBody3D = \
	get_node_or_null("PhysicalDoors/Portas/East") as StaticBody3D

@onready var west_door: StaticBody3D = \
	get_node_or_null("PhysicalDoors/Portas/West") as StaticBody3D

@onready var room_trigger: Area3D = \
	get_node_or_null("RoomTrigger") as Area3D

# =============================================================
# INIMIGOS
# =============================================================

const ENEMY_SCENES = [
	preload("res://Assets/Scenes/3D/inimigos/Fantasma-asma.tscn"),
	preload("res://Assets/Scenes/3D/inimigos/Carcere-perigoso.tscn"),
	preload("res://Assets/Scenes/3D/inimigos/Esqueleto-Toureiro.tscn"),
	preload("res://Assets/Scenes/3D/inimigos/Esqueleto-mosqueteiro.tscn")
]
const ENEMY_SPAWN_FEEDBACK = preload("res://Assets/Scripts/Enemies/3D/enemy_spawn_feedback.gd")

# ============================================================
# CONFIGURAÇÃO DA INTERAÇÃO
# ============================================================

func _configurar_interacao_melhorias() -> void:
	# Esta sala não possui uma mesa de melhorias.
	if area_interacao_melhorias == null:
		return

	# A mesa existe, mas a referência ao popup está faltando.
	if popup_melhorias == null:
		push_warning(
			"Esta sala tem uma mesa de melhorias, "
			+ "mas não encontrou o UpgradePopup."
		)
		return

	if not area_interacao_melhorias.body_entered.is_connected(
		_ao_entrar_area_melhorias
	):
		area_interacao_melhorias.body_entered.connect(
			_ao_entrar_area_melhorias
		)

	if not area_interacao_melhorias.body_exited.is_connected(
		_ao_sair_area_melhorias
	):
		area_interacao_melhorias.body_exited.connect(
			_ao_sair_area_melhorias
		)

	if indicador_interacao_melhorias != null:
		indicador_interacao_melhorias.visible = false
		SettingsManager.bindings_changed.connect(_atualizar_indicador_melhorias)
		SettingsManager.input_device_changed.connect(_atualizar_indicador_melhorias)
		_atualizar_indicador_melhorias()


# ============================================================
# DETECÇÃO DO JOGADOR
# ============================================================

func _ao_entrar_area_melhorias(body: Node3D) -> void:
	if not body.is_in_group("Player3d"):
		return

	jogador_perto_mesa_melhorias = true

	if indicador_interacao_melhorias != null:
		_atualizar_indicador_melhorias()
		indicador_interacao_melhorias.visible = true

func _ao_sair_area_melhorias(body: Node3D) -> void:
	if not body.is_in_group("Player3d"):
		return

	jogador_perto_mesa_melhorias = false

	if indicador_interacao_melhorias != null:
		indicador_interacao_melhorias.visible = false


# ============================================================
# TECLA DE INTERAÇÃO
# ============================================================

func _unhandled_input(event: InputEvent) -> void:
	_abrir_melhorias_se_solicitado(event)

func _abrir_melhorias_se_solicitado(event: InputEvent) -> void:
	if not SettingsManager.action_pressed_once(event, &"interact"):
		return

	if not jogador_perto_mesa_melhorias:
		return

	if popup_melhorias == null:
		return

	if popup_melhorias.has_method("abrir"):
		popup_melhorias.call("abrir")
		get_viewport().set_input_as_handled()


func _atualizar_indicador_melhorias(_controller: bool = false) -> void:
	if is_instance_valid(indicador_interacao_melhorias):
		var device := SettingsManager.CONTROLLER if SettingsManager.using_controller else SettingsManager.KEYBOARD
		var binding := SettingsManager.get_binding("interact", device)
		indicador_interacao_melhorias.text = "%s: Melhorias" % SettingsManager.binding_label(binding)


# =============================================================
# INICIALIZAÇÃO
# =============================================================

func _enter_tree() -> void:
	add_to_group(&"audio_door")

func _ready() -> void:
	set_physics_process(false)
	_configurar_interacao_melhorias()
	_prepare_door_animations()
	if room_camera != null:
		room_camera.current = false

	if room_trigger != null:
		var trigger_callback := Callable(
			self,
			"_on_room_trigger_body_entered"
		)

		if not room_trigger.body_entered.is_connected(trigger_callback):
			room_trigger.body_entered.connect(trigger_callback)
		if not room_trigger.body_exited.is_connected(_on_room_trigger_body_exited):
			room_trigger.body_exited.connect(_on_room_trigger_body_exited)
	else:
		push_warning("RoomTrigger não encontrado na sala: " + name)


	# Detecta quando o jogador entra ou sai da sala.
	if combat_area != null:

		var entered_callback := \
			Callable(self, "_on_combat_area_body_entered")

		var exited_callback := \
			Callable(self, "_on_combat_area_body_exited")

		if not combat_area.body_entered.is_connected(
			entered_callback
		):
			combat_area.body_entered.connect(
				entered_callback
			)

		if not combat_area.body_exited.is_connected(
			exited_callback
		):
			combat_area.body_exited.connect(
				exited_callback
			)

	else:
		push_warning(
			"CombatArea não encontrada na sala: " + str(name)
		)

	# A sala começa escura enquanto o jogador está fora.
	set_room_light_negative(true)


	# Configura o teletransporte da sala de ligação do boss.
	if is_boss_link:
		if boss_teleport_area == null:
			push_error(
				"Room: TeleporteArea não encontrada na sala: "
				+ str(name)
			)
		else:
			var teleport_callback := Callable(
				self,
				"_on_boss_teleport_body_entered"
			)

			if not boss_teleport_area.body_entered.is_connected(
				teleport_callback
			):
				boss_teleport_area.body_entered.connect(
					teleport_callback
				)
	# Inicializa as portas após a configuração da sala.
	# Isso também permite ao gerador definir as conexões.
	call_deferred("_initialize_physical_doors")

func _initialize_physical_doors() -> void:
	# Preserva o bloqueio físico mesmo quando a animação ainda está aberta.
	_apply_physical_door_state(_doors_locked)
	_update_door_animations(_door_visual_locked, false)
	_door_state_initialized = true


# =============================================================
# IDENTIFICAÇÃO DO JOGADOR
# =============================================================

func _is_player_body(body: Node3D) -> bool:

	return (
		body.is_in_group("Player3d")
		or body.is_in_group("Player")
	)


# =============================================================
# ENTRADA E SAÍDA DO JOGADOR
# =============================================================

func _on_combat_area_body_entered(body: Node3D) -> void:
	if not _is_player_body(body):
		return

	set_room_light_negative(false)

func _on_combat_area_body_exited(body: Node3D) -> void:

	if not _is_player_body(body):
		return

	# A luz volta a ser negativa ao sair.
	set_room_light_negative(true)

func _on_room_trigger_body_entered(body: Node3D) -> void:
	if not _is_player_body(body):
		return

	var id_baralho: String = str(room_id) if room_id >= 0 else str(get_path())
	BaralhoCartas.entrar_sala(id_baralho, body)
	EspelhosSala.entrar_sala(self, body)
	VitrolaSala.entrar_sala(self, body)

	# Tambem avisa nas salas ja visitadas ou sem combate automatico.
	jogador_entrou_sala.emit()
	marcar_explorada()

	if state != RoomState.INACTIVE:
		return

	if not combat_room or not auto_start_combat:
		return

	# O sinal dispara quando apenas uma parte do jogador toca o trigger.
	# Confirma a entrada completa após o movimento, antes de bloquear a sala.
	_pending_combat_player = body
	set_physics_process(true)
	_try_start_pending_combat.call_deferred()

func _on_room_trigger_body_exited(body: Node3D) -> void:
	if body == _pending_combat_player:
		_cancel_pending_combat()

func _physics_process(_delta: float) -> void:
	_try_start_pending_combat.call_deferred()

func _cancel_pending_combat() -> void:
	_pending_combat_player = null
	set_physics_process(false)

func _try_start_pending_combat() -> void:
	if state != RoomState.INACTIVE or not combat_room or not auto_start_combat:
		_cancel_pending_combat()
		return
	if not is_instance_valid(_pending_combat_player) or not is_instance_valid(room_trigger):
		_cancel_pending_combat()
		return
	if not room_trigger.overlaps_body(_pending_combat_player):
		_cancel_pending_combat()
		return

	if _player_fully_inside_trigger(_pending_combat_player):
		start_room()

func _player_fully_inside_trigger(body: Node3D) -> bool:
	var collider := body.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collider == null or collider.shape == null:
		return false

	var bounds: AABB
	if collider.shape is BoxShape3D:
		var size: Vector3 = (collider.shape as BoxShape3D).size
		bounds = AABB(-size * 0.5, size)
	else:
		var mesh: ArrayMesh = collider.shape.get_debug_mesh()
		if mesh == null:
			return false
		bounds = mesh.get_aabb()

	# O RoomTrigger fica inteiramente do lado de dentro das portas.
	# Testa os cantos do collider com escala e rotação no espaço do trigger.
	# Só X/Z importam: o trigger é uma faixa fina próxima do chão.
	for child in room_trigger.get_children():
		var trigger_shape := child as CollisionShape3D
		if trigger_shape == null or trigger_shape.disabled:
			continue
		var trigger_box := trigger_shape.shape as BoxShape3D
		if trigger_box == null:
			continue

		var half_size: Vector3 = trigger_box.size * 0.5
		var relative: Transform3D = trigger_shape.global_transform.affine_inverse() * collider.global_transform
		var fully_inside: bool = true
		for corner in range(8):
			var point: Vector3 = relative * bounds.get_endpoint(corner)
			if absf(point.x) > half_size.x or absf(point.z) > half_size.z:
				fully_inside = false
				break
		if fully_inside:
			return true

	return false


# =============================================================
# ILUMINAÇÃO
# =============================================================

func set_room_light_negative(negative: bool) -> void:

	# Mantém o funcionamento da iluminação negativa existente.
	if area_light_3d != null:
		area_light_3d.light_negative = negative

	if area_light_3d_2 != null:
		area_light_3d_2.light_negative = negative

	# Controla as luzes das tochas da própria sala.
	_definir_luzes_tochas(self, not negative)

func _definir_luzes_tochas(no: Node, acender: bool):

	if no is OmniLight3D and no.is_in_group("LuzesTochas"):
		var luz := no as OmniLight3D

		# As tochas nunca devem funcionar como luzes negativas.
		luz.light_negative = false

		# Desliga ou liga a iluminação de verdade.
		luz.visible = acender

		# Interrompe o processamento da animação quando a sala está inativa.
		var controlador: Node = luz.get_parent()

		if controlador != null and controlador.has_method("definir_ativa"):
			controlador.call("definir_ativa", acender)

	for filho in no.get_children():
		_definir_luzes_tochas(filho, acender)

# =============================================================
# INICIAR COMBATE
# =============================================================

func start_room() -> void:
	if state != RoomState.INACTIVE:
		return

	if not combat_room:
		return

	var jogador_entrada: Node3D = _pending_combat_player
	_cancel_pending_combat()
	state = RoomState.ACTIVE

	# Também cobre uma arena iniciada diretamente (sem o link de teleporte).
	var apresentacao: Node = get_node_or_null("CutsceneTouro")
	if is_instance_valid(jogador_entrada) and apresentacao != null and apresentacao.has_method(&"preparar_entrada"):
		apresentacao.call(&"preparar_entrada", jogador_entrada)

	print("Sala iniciada: ", name)

	# A entrada completa já foi confirmada. Bloqueia a passagem sem atraso,
	# antes que o jogador possa retornar pelo vão durante a animação.
	_apply_physical_door_state(true)

	# Preserva o intervalo visual, com as colisões já ativadas.
	await get_tree().create_timer(door_close_delay, false).timeout

	# Impede fechar a sala se ela já tiver sido concluída.
	if state != RoomState.ACTIVE:
		return

	# Inicia a animação de fechamento após o atraso visual.
	lock_doors()

	# Os inimigos aparecem após o bloqueio das portas.
	spawn_enemies.call_deferred()

# =============================================================
# SPAWN DOS INIMIGOS
# =============================================================

func spawn_enemies() -> void:

	# O combate inicia a primeira onda uma única vez.
	if state != RoomState.ACTIVE or onda_atual != 0:
		return
	_spawn_onda(1)


func _spawn_onda(numero_onda: int) -> void:

	if state != RoomState.ACTIVE:
		return
	if not is_inside_tree() or is_queued_for_deletion():
		return
	if _spawn_onda_em_andamento or numero_onda != onda_atual + 1 or enemies_alive > 0:
		return

	if enemy_spawns == null:
		push_error(
			"EnemySpawns não encontrado na sala: " + str(name)
		)
		clear_room()
		return

	onda_atual = numero_onda
	_spawn_onda_em_andamento = true
	enemies_alive = 0

	for spawn in enemy_spawns.get_children():

		if not spawn is Marker3D:
			continue

		var enemy_scene: PackedScene = null

		if spawn is EnemySpawnPredefinido:
			var ponto: EnemySpawnPredefinido = spawn as EnemySpawnPredefinido
			if usar_ondas:
				enemy_scene = ponto.obter_cena_onda(onda_atual)
				# Campo vazio significa não spawnar nessa onda, sem usar fallback.
				if enemy_scene == null:
					continue
			else:
				enemy_scene = ponto.cena_inimigo

			if enemy_scene == null:
				push_warning(
					"Cena Inimigo não definida no ponto %s da sala %s."
					% [spawn.name, name]
				)
				continue
		else:
			# Salas em ondas usam apenas os pontos configurados no Inspetor.
			# Os marcadores aleatórios continuam funcionando no combate original.
			if usar_ondas:
				if onda_atual == 1:
					push_warning("Use EnemySpawnPredefinido para configurar ondas: " + str(spawn.name))
				continue
			if ENEMY_SCENES.is_empty():
				push_warning("A lista ENEMY_SCENES está vazia.")
				continue

			enemy_scene = ENEMY_SCENES.pick_random()

		if enemy_scene == null or not enemy_scene.can_instantiate():
			push_warning("Cena de inimigo inválida no ponto: " + str(spawn.name))
			continue

		var enemy_node: Node = enemy_scene.instantiate()
		var enemy: Node3D = enemy_node as Node3D

		if enemy == null:
			enemy_node.free()
			push_warning("A cena do inimigo precisa ter uma raiz Node3D.")
			continue

		if usar_ondas:
			var ai_onda: Node = enemy.get_node_or_null("EnemyAI")
			if ai_onda == null or not ai_onda.has_method("setup_room"):
				enemy.free()
				push_warning("Cena sem EnemyAI válido no ponto: " + str(spawn.name))
				continue

		var current_scene: Node = get_tree().current_scene

		if current_scene == null:
			enemy.free()
			push_error("Não foi possível encontrar a cena principal.")
			continue

		# Adiciona o inimigo ao mundo, como no spawn original.
		# A associacao e feita antes do _ready do inimigo e nao depende de seu nome.
		enemy.set_meta(&"audio_room_id", get_instance_id())
		var enemy_scene_name: String = enemy_scene.resource_path.get_file().get_basename().to_lower()
		if enemy_scene_name in ["esqueleto-toureiro", "esqueleto-mosqueteiro"]:
			enemy.add_to_group(&"audio_skeleton")
		if victory_scene != null and enemy.has_signal(&"morte_finalizada"):
			if enemy.has_signal(&"morreu"):
				enemy.connect(&"morreu", _on_boss_defeated, CONNECT_ONE_SHOT)
			enemy.connect(
				&"morte_finalizada",
				_on_boss_death_finished,
				CONNECT_DEFERRED | CONNECT_ONE_SHOT
			)
		current_scene.add_child(enemy)

		# Usa exatamente a posição global do marcador, inclusive sua altura.
		enemy.global_position = spawn.global_position
		ENEMY_SPAWN_FEEDBACK.tocar(self, enemy)

		# Associa o inimigo à sala para a IA e o controle do combate.
		var enemy_ai: Node = enemy.get_node_or_null("EnemyAI")
		enemies_alive += 1
		if enemy_ai != null and enemy_ai.has_method("setup_room"):
			enemy_ai.call("setup_room", self)

	_spawn_onda_em_andamento = false
	if usar_ondas:
		print("Onda ", onda_atual, "/", quantidade_ondas, " em ", name, ": ", enemies_alive, " inimigos")
	else:
		print("Inimigos na sala ", name, ": ", enemies_alive)

	# Ondas vazias também avançam, evitando trancar a sala sem inimigos.
	_verificar_fim_onda()


func _verificar_fim_onda() -> void:
	if state != RoomState.ACTIVE or onda_atual == 0 or enemies_alive > 0:
		return
	if _spawn_onda_em_andamento or _aguardando_proxima_onda:
		return

	if not usar_ondas or onda_atual >= quantidade_ondas:
		clear_room()
		return

	# Mantém o combate, as portas e a música ativos entre as ondas.
	_aguardando_proxima_onda = true
	var proxima_onda: int = onda_atual + 1
	await get_tree().create_timer(intervalo_entre_ondas, false).timeout
	if not is_inside_tree() or is_queued_for_deletion() or state != RoomState.ACTIVE:
		return
	_aguardando_proxima_onda = false
	# Evita criar novos corpos no mesmo callback de morte da onda anterior.
	_spawn_onda.call_deferred(proxima_onda)

func _on_boss_defeated() -> void:
	if _vitoria_registrada or victory_scene == null or not is_inside_tree():
		return
	var game_scene := get_tree().current_scene
	if game_scene == null or (game_scene != self and not game_scene.is_ancestor_of(self)):
		return

	# Congela o cronômetro no golpe final, antes da animação e dos créditos.
	_vitoria_registrada = SaveManager.concluir_partida()
	if not _vitoria_registrada:
		push_warning("Não foi possível gravar a vitória. Uma nova tentativa será feita ao terminar a animação.")


func _on_boss_death_finished() -> void:
	if not is_inside_tree():
		return

	var tree := get_tree()
	var game_scene := tree.current_scene
	if game_scene == null or (game_scene != self and not game_scene.is_ancestor_of(self)):
		return

	# Fallback para outros chefes e para uma possível falha de gravação.
	_on_boss_defeated()
	var result := tree.change_scene_to_packed(victory_scene)
	if result != OK:
		push_error("Não foi possível abrir a cena de vitória: %s" % error_string(result))


# =============================================================
# MORTE DOS INIMIGOS
# =============================================================

func enemy_defeated() -> void:

	if state != RoomState.ACTIVE:
		return

	if enemies_alive <= 0:
		return

	enemies_alive -= 1

	print(
		"Inimigos restantes em ",
		name,
		": ",
		enemies_alive
	)

	if enemies_alive == 0:
		_verificar_fim_onda()


# =============================================================
# CONCLUIR A SALA
# =============================================================

func clear_room() -> void:

	if state == RoomState.CLEARED:
		return

	state = RoomState.CLEARED
	enemies_alive = 0
	_aguardando_proxima_onda = false
	explored = true

	print("Sala concluída: ", name)

	# Abre as portas e permite continuar a exploração.
	unlock_doors()
	# A arena do boss pode concluir sem nenhuma porta fisica conectada.
	combate_encerrado.emit()

	# Persiste a conclusão da sala.
	_salvar_progresso()


# =============================================================
# CONTROLE DAS PORTAS
# =============================================================

func lock_doors() -> void:

	_apply_door_state(true)

	print("Portas fechadas: ", name)

func unlock_doors() -> void:

	_apply_door_state(false)

	print("Portas abertas: ", name)

func _apply_door_state(locked: bool, emit_audio: bool = true) -> void:
	var has_physical_door: bool = _apply_physical_door_state(locked)
	var state_changed: bool = _door_state_initialized and _door_visual_locked != locked
	_update_door_animations(locked, emit_audio and state_changed)
	_door_visual_locked = locked
	_door_state_initialized = true
	if not emit_audio or not state_changed or not has_physical_door:
		return
	# Todas as portas mudam juntas: emite um unico som para a sala.
	if locked:
		fechamento_iniciado.emit()
	else:
		abertura_iniciada.emit()

func _apply_physical_door_state(locked: bool) -> bool:
	var north_applied: bool = _apply_single_door(
		north_door,
		DoorDirection.NORTH,
		locked
	)

	var south_applied: bool = _apply_single_door(
		south_door,
		DoorDirection.SOUTH,
		locked
	)

	var east_applied: bool = _apply_single_door(
		east_door,
		DoorDirection.EAST,
		locked
	)

	var west_applied: bool = _apply_single_door(
		west_door,
		DoorDirection.WEST,
		locked
	)

	_doors_locked = locked
	return north_applied or south_applied or east_applied or west_applied

func _prepare_door_animations() -> void:
	var model: Node = get_node_or_null("Model")
	if model == null:
		return

	for node in model.find_children("*", "AnimationPlayer", true, false):
		var player := node as AnimationPlayer
		var library := AnimationLibrary.new()
		var animation_names: PackedStringArray = player.get_animation_list()
		animation_names.sort()
		for action: StringName in [&"abrindo", &"fechando"]:
			var combined := Animation.new()
			combined.length = 0.0
			var tracks: Dictionary = {}
			for animation_name in animation_names:
				# O GLB exporta cada porta em uma animação: abrindo, abrindo_001...
				if not str(animation_name).get_file().begins_with(str(action)):
					continue
				var source: Animation = player.get_animation(animation_name)
				combined.length = maxf(combined.length, source.length)
				for track in source.get_track_count():
					var key: String = "%s:%s" % [source.track_get_type(track), source.track_get_path(track)]
					var motion: float = 0.0
					if source.track_get_type(track) == Animation.TYPE_POSITION_3D:
						var start: Vector3 = source.track_get_key_value(track, 0)
						for frame in source.track_get_key_count(track):
							var value: Vector3 = source.track_get_key_value(track, frame)
							motion = maxf(motion, start.distance_squared_to(value))
					# O importador inclui poses fixas das outras portas em cada clip.
					# Prefere o movimento completo quando uma propriedade se repete.
					if not tracks.has(key) or motion > float(tracks[key]["motion"]):
						tracks[key] = {"source": source, "track": track, "motion": motion}

			for entry: Dictionary in tracks.values():
				var source: Animation = entry["source"]
				source.copy_track(int(entry["track"]), combined)

			if combined.get_track_count() > 0:
				# Um único playback move todas as portas ao mesmo tempo.
				combined.loop_mode = Animation.LOOP_NONE
				library.add_animation(action, combined)

		if library.get_animation_list().is_empty():
			continue
		player.add_animation_library(&"portas_sala", library)
		_door_animation_players.append(player)

func _update_door_animations(locked: bool, animate: bool) -> void:
	var requested: StringName = &"portas_sala/fechando" if locked else &"portas_sala/abrindo"
	for player in _door_animation_players:
		var action: StringName = requested
		var backwards: bool = false
		if not player.has_animation(action):
			# O modelo do Carcereiro só possui fechamento: abre pelo mesmo clip invertido.
			action = &"portas_sala/abrindo" if locked else &"portas_sala/fechando"
			backwards = true
			if not player.has_animation(action):
				continue
		# Chamadas repetidas não reiniciam uma transição em andamento.
		if _door_state_initialized and _door_visual_locked == locked:
			continue
		if animate and player.is_playing():
			# Inverte a transição atual sem trocar a curva nem saltar de pose.
			var position: float = player.current_animation_position
			var speed: float = -1.0 if player.get_playing_speed() > 0.0 else 1.0
			player.play(player.current_animation, -1.0, speed, speed < 0.0)
			player.seek(position, true)
			continue
		player.play(action, -1.0, -1.0 if backwards else 1.0, backwards)
		if animate:
			player.advance(0.0)
		else:
			# Exploração e carregamento de save já exibem a pose correta.
			player.seek(0.0 if backwards else player.get_animation(action).length, true)
			player.pause()

func _apply_single_door(
	door: StaticBody3D,
	direction: DoorDirection,
	locked: bool
	) -> bool:

	# Portas que não fazem parte do mapa ficam desativadas.
	if not has_connection(direction):

		_set_door_blocked(door, false)
		return false

	if door == null:

		push_warning(
			"Sala " + str(name)
			+ " possui conexão " + str(direction)
			+ " mas não possui o StaticBody3D da porta."
		)

		return false

	return _set_door_blocked(door, locked)

func _set_door_blocked(
	door: StaticBody3D,
	blocked: bool
	) -> bool:

	if door == null:
		return false

	var found_shape: bool = false

	for child in door.get_children():

		if child is CollisionShape3D:

			var shape: CollisionShape3D = child as CollisionShape3D

			# blocked = true  -> colisão ativada
			# blocked = false -> colisão desativada
			# Deferred evita alterar a física durante uma consulta.
			shape.set_deferred("disabled", not blocked)

			found_shape = true

	if not found_shape:

		push_warning(
			"StaticBody3D " + str(door.name)
			+ " não possui CollisionShape3D filho."
		)

	return found_shape

# =============================================================
# CONEXÕES DA SALA
# =============================================================

func has_connection(direction: DoorDirection) -> bool:

	return (connections & int(direction)) != 0


# =============================================================
# CÂMERA
# =============================================================

func ativar_camera() -> void:

	# Cobre a entrada por teletransporte, sem depender da altura do trigger.
	jogador_entrou_sala.emit()

	if room_camera == null:

		push_warning(
			"Câmera não encontrada na sala: " + str(name)
		)

		return

	print("Ativando câmera da sala: ", name)

	room_camera.make_current()

func desativar_camera() -> void:

	if room_camera == null:
		return

	room_camera.current = false

# =============================================================
# TELETRANSPORTE PARA A ARENA DO BOSS
# =============================================================

func _on_boss_teleport_body_entered(body: Node3D) -> void:
	
	print("TELEPORTE: corpo detectado: ", body.name)

	if not is_boss_link:
		print("ERRO: Is Boss Link está desativado.")
		return

	if boss_teleporting:
		print("TELEPORTE: já está em andamento.")
		return

	if not _is_player_body(body):
		print("ERRO: corpo não pertence ao grupo Player3d ou Player.")
		return

	if boss_scene == null:
		print("ERRO: Boss Scene não foi configurada.")
		return

	print("TELEPORTE: configurações corretas. Iniciando...")
	boss_teleporting = true

	if boss_arena_instance == null:
		var instance := boss_scene.instantiate() as Node3D

		if instance == null:
			push_error("ERRO: a raiz da arena precisa ser Node3D.")
			boss_teleporting = false
			return

		boss_arena_instance = instance
		get_tree().current_scene.add_child(instance)
		instance.global_position = boss_arena_position

	var spawn := boss_arena_instance.find_child(
		"PlayerBSSP", true, false
	) as Marker3D

	if spawn == null:
		push_error("ERRO: BossSpawnPoint não encontrado.")
		boss_teleporting = false
		return

	print("TELEPORTE: destino encontrado: ", spawn.global_position)

	# Teletransporta o jogador para a arena.
	body.global_position = spawn.global_position + Vector3.UP

	if body is CharacterBody3D:
		(body as CharacterBody3D).velocity = Vector3.ZERO

	# Interrompe o input no mesmo instante do teleporte, antes de aguardar
	# o RoomTrigger, o fechamento das portas e o spawn do chefe.
	var apresentacao: Node = boss_arena_instance.get_node_or_null("CutsceneTouro")
	if apresentacao != null and apresentacao.has_method(&"preparar_entrada"):
		apresentacao.call(&"preparar_entrada", body)

	print("TELEPORTE: jogador movido com sucesso.")

	# Aguarda a atualização da física após o teletransporte.
	await get_tree().physics_frame

	# Ativa a câmera da arena do boss.
	var boss_room := boss_arena_instance as Room

	if boss_room != null:
		boss_room.ativar_camera()
		print("BOSS: câmera da arena ativada.")
	else:
		push_error(
			"BOSS: a raiz da arena não possui o script Room."
		)

	boss_teleporting = false
	
	
	
