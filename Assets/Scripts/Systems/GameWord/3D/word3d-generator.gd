extends Node3D
class_name WorldGenerator3D


# ============================================================
# VISÃO GERAL
# ============================================================
#
# O gerador trabalha em DUAS FASES:
#
# 1) PLANEJAMENTO (somente dados, nenhum nó é criado)
#    Cada cena é analisada UMA vez (GenTemplate): posição local dos
#    marcadores de porta + polígono convexo (X/Z) da CombatArea.
#    Cada sala planejada (GenRoom) tem Transform3D, polígono no mundo
#    e as ligações porta-a-porta. Posicionar uma sala = calcular
#    matematicamente a rotação (múltiplos de 90°) e a translação que
#    faz os dois marcadores coincidirem, e testar overlap com TODAS
#    as salas já planejadas (SAT em polígonos convexos). Como nada é
#    instanciado, desfazer (backtracking) é gratuito e não deixa
#    estado sujo.
#
#    Ordem: START -> caminho principal (DFS com backtracking)
#           -> branches -> loops -> fechamento (DFS) -> validação.
#
# 2) MATERIALIZAÇÃO
#    Só um plano 100% válido é instanciado. Depois disso o mundo REAL
#    (nós, marcadores, CollisionShape3D globais) é validado de novo,
#    de forma independente da matemática do planejamento.
#
# Alinhamento de portas é feito no plano X/Z; o Y da sala nova é
# herdado da sala pai (evita salas "degrau" se os marcadores tiverem
# alturas diferentes entre cenas).


# ============================================================
# PLAYER
# ============================================================

@export_category("Player")

@export var player_scene: PackedScene


# ============================================================
# MAPA
# ============================================================

@export_category("Mapa")

@export_range(2, 8, 1)
var main_room_count: int = 5

@export_range(1, 40, 1)
var corridor_room_count: int = 12

@export_range(0, 10, 1)
var branch_count: int = 0

@export_range(0, 10, 1)
var loop_count: int = 0

@export_category("Estrutura do Labirinto")

@export_range(1, 20, 1)
var min_branch_length: int = 2

@export_range(1, 20, 1)
var max_branch_length: int = 5

@export_range(0, 100, 1)
var side_branch_chance: int = 35

@export_range(1, 10, 1)
var max_branch_depth: int = 2

@export_range(0, 100, 1)
var branch_loop_chance: int = 25

@export_range(1, 10, 1)
var max_loop_bridge_rooms: int = 3

@export_range(5, 30, 1)
var max_branch_rooms_total: int = 40

@export_range(5.0, 1000.0, 1.0)
var loop_search_distance: float = 250.0

# ============================================================
# SALAS
# ============================================================

@export_category("Salas")

@export_dir
var large_rooms_path: String = "res://Assets/Scenes/3D/Mapa/rooms/combat/Sala-Grande/"

@export_dir
var small_rooms_path: String = "res://Assets/Scenes/3D/Mapa/rooms/combat/Sala-Pequena/"

@export_dir
var boss_rooms_path: String = "res://Assets/Scenes/3D/Mapa/rooms/boss/pre-boss-room/"

@export_dir
var boss_link_rooms_path: String = "res://Assets/Scenes/3D/Mapa/rooms/boss/boss-link/"

# ============================================================
# SALAS DE UPGRADE
# ============================================================

@export_category("Salas de Upgrade")

@export_dir
var upgrade_rooms_path: String = "res://Assets/Scenes/3D/Mapa/rooms/upgrade/"

@export_range(0, 10, 1)
var upgrade_room_count: int = 0


@export var boss_room_scene: PackedScene

# ============================================================
# LOJA: UM OBJETO EM UMA SALA EXISTENTE DO ANDAR
# ============================================================

@export_category("Loja")
@export var loja_scene: PackedScene = preload("res://Assets/Scenes/Loja/LojaMundo.tscn")
@export var loja_spawn_path: NodePath = NodePath("LojaSpawn")

var loja_instancia: Node3D = null
var sala_loja_id: int = -1

# ============================================================
# GERAÇÃO
# ============================================================

@export_category("Geração")

@export var use_random_seed: bool = true

@export var random_seed: int = 0

@export_range(1, 100, 1)
var generation_attempts: int = 50

@export var prevent_room_overlap: bool = true

# Penetração máxima (em unidades do mundo) tolerada entre duas áreas
# físicas antes de contar como overlap. Contato de borda (penetração 0)
# nunca é overlap. NÃO encolhe a CollisionShape: só absorve ruído de
# ponto flutuante / paredes que se tocam na porta. 0.0 = estrito.
@export_range(0.0, 10.0, 0.01)
var collision_inset: float = 0.05

# Distância máxima (X/Z) entre duas portas livres para um LOOP.
@export_range(0.0, 1.0, 0.01)
var loop_connection_tolerance: float = 0.35

enum FootprintSource {
	COMBAT_AREA,
	COMBAT_AND_MESHES
}

# De onde vem a "área ocupada" da sala:
# COMBAT_AREA         -> só CombatArea/CollisionShape3D
# COMBAT_AND_MESHES   -> CombatArea + AABB de todos os MeshInstance3D
#                        (paredes, chão, props). Mais seguro: a CombatArea
#                        costuma ser menor que a sala visual.
# Para excluir um mesh (ex.: decoração que vaza), coloque-o no grupo
# "footprint_ignore".
@export var footprint_source: FootprintSource = FootprintSource.COMBAT_AND_MESHES

# Margem extra (em todos os lados) somada à pegada da sala.
@export_range(0.0, 20.0, 0.05)
var footprint_padding: float = 0.0

# Distância mínima (unidades do mundo) entre salas que NÃO estão
# conectadas entre si. 0 = podem encostar. Valores maiores espalham o
# mapa e dão folga para paredes/props. Com valor > 0 os loops (que exigem
# portas coincidentes entre salas não ligadas) praticamente deixam de ocorrer.
@export_range(0.0, 50.0, 0.1)
var room_clearance: float = 3.0

# ============================================================
# ESPAÇAMENTO ENTRE SALAS GRANDES
# ============================================================
#
# Esta regra existe para resolver um problema diferente de "overlap":
# duas salas grandes podem não estar fisicamente sobrepostas, mas ainda
# podem ficar coladas/lado a lado, fazendo parecer que o corredor entre
# elas não existe.
#
# Quando habilitada, duas salas grandes precisam ter pelo menos o espaço
# equivalente à menor dimensão de uma sala pequena de passagem entre
# seus limites. Isso é calculado automaticamente a partir dos templates
# pequenos com 2 ou mais portas.
#
# large_room_min_gap = 0.0 significa "calcular automaticamente".
# Se você colocar um valor > 0, esse valor passa a ser usado diretamente.
@export_category("Espaçamento especial entre salas")

@export var enforce_large_room_spacing: bool = true

# Distância mínima entre DUAS salas grandes que NÃO são diretamente ligadas.
# 0 = cálculo automático baseado nas salas pequenas de passagem.
@export_range(0.0, 5000.0, 1.0)
var large_room_min_gap: float = 0.0

@export var enforce_large_small_spacing: bool = true

# Distância mínima entre uma sala grande e uma sala pequena que NÃO são
# diretamente ligadas. 0 = usar room_clearance.
# Salas diretamente conectadas continuam encostando porta-a-porta.
@export_range(0.0, 5000.0, 1.0)
var large_small_min_gap: float = 0.0

@export_range(0.0, 50.0, 0.1)
var small_room_min_gap: float = 0.0

@export_category("Forma do mapa")

@export_range(0.0, 100.0, 1.0)
var cluster_strength: float = 35.0

@export_range(0.0, 100.0, 1.0)
var turn_preference: float = 30.0

@export_range(0.0, 100.0, 1.0)
var proximity_preference: float = 25.0

@export_range(0.0, 100.0, 1.0)
var randomness_preference: float = 15.0

@export var allow_room_rotation: bool = false


# ============================================================
# DEBUG
# ============================================================

@export_category("Debug")

@export var debug_log: bool = true

# Loga cada candidato testado / overlap rejeitado (muito texto).
@export var verbose_log: bool = false

# Desenha em vermelho a pegada que o gerador usa para cada sala.
# Se o desenho não cobrir a sala inteira, o overlap visual vem daí.
@export var debug_draw_footprints: bool = true


# ============================================================
# DIREÇÕES
# ============================================================

const DIRECTIONS: Array[String] = [
	"North",
	"East",
	"South",
	"West"
]

const OPPOSITE: Dictionary = {
	"North": "South",
	"East": "West",
	"South": "North",
	"West": "East"
}

const DIRECTION_VECTORS: Dictionary = {
	"North": Vector3(0, 0, -1),
	"East": Vector3(1, 0, 0),
	"South": Vector3(0, 0, 1),
	"West": Vector3(-1, 0, 0)
}

const DIRECTION_FLAGS: Dictionary = {
	"North": 1,
	"South": 2,
	"East": 4,
	"West": 8
}

# Aceita Doors/North... e também Doors/N...
const DOOR_NODE_NAMES: Dictionary = {
	"North": ["North", "N"],
	"East": ["East", "E"],
	"South": ["South", "S"],
	"West": ["West", "W"]
}

# Limites de busca (evitam travar o jogo em casos impossíveis).
const MAX_MAIN_PATH_STEPS: int = 9000
const MAX_SEAL_STEPS: int = 4000
const CANDIDATES_PER_STEP: int = 20
const BRANCH_CANDIDATES_PER_STEP: int = 256
const TERMINAL_OVERLAP_AREA_TOLERANCE: float = 0.05
const UNLINKED_OVERLAP_AREA_TOLERANCE: float = 0.1
const UNLINKED_OVERLAP_DEPTH_LIMIT: float = 0.35
# Tolerância (X/Z) para considerar duas portas conectadas coincidentes.
const DOOR_ALIGNMENT_EPSILON: float = 0.2

# Quanto a pegada de uma sala pode passar do marcador da porta (para fora).
# É a região de conexão: duas salas conectadas podem se interpenetrar
# exatamente por esse "excesso" de cada lado, e só por ele.
const MAX_DOOR_OVERHANG: float = 0.5


# ============================================================
# CLASSES INTERNAS (dados puros do planejamento)
# ============================================================

class GenTemplate extends RefCounted:
	var scene: PackedScene = null
	var path: String = ""
	var is_large: bool = false
	var valid: bool = false
	var has_spawn: bool = false
	var connections: int = 0
	var door_dirs: Array[String] = []
	# direção -> Vector3 (posição local do marcador, relativa à raiz)
	var door_pos: Dictionary = {}
	# polígono convexo X/Z em espaço local da sala
	var footprint: PackedVector2Array = PackedVector2Array()
	# direção -> quanto a pegada passa do marcador, para fora (região de conexão)
	var door_overhang: Dictionary = {}

	func door_count() -> int:
		return door_dirs.size()


class GenRoom extends RefCounted:
	# id == índice em WorldGenerator3D.plan
	var id: int = -1
	var template: GenTemplate = null
	var room_type: String = ""
	var xform: Transform3D = Transform3D.IDENTITY
	# polígono X/Z no espaço do gerador
	var footprint: PackedVector2Array = PackedVector2Array()
	var bounds: Rect2 = Rect2()
	# direção local -> id do vizinho (guardamos ids, não referências,
	# para não criar ciclos de RefCounted)
	var neighbors: Dictionary = {}
	# direção local -> direção da porta do vizinho
	var neighbor_doors: Dictionary = {}
	# direção local -> true quando a ligação é um loop (usa tolerância)
	var loop_links: Dictionary = {}


class GenCandidate extends RefCounted:
	var template: GenTemplate = null
	var parent_dir: String = ""
	var new_dir: String = ""
	var xform: Transform3D = Transform3D.IDENTITY
	var footprint: PackedVector2Array = PackedVector2Array()
	var extra_links: Array = []


# ============================================================
# DADOS DA GERAÇÃO
# ============================================================

var rng := RandomNumberGenerator.new()

var large_rooms: Array[PackedScene] = []

var small_rooms: Array[PackedScene] = []

var large_templates: Array[GenTemplate] = []

var small_templates: Array[GenTemplate] = []

# Cenas exclusivas das salas de boss.
var boss_rooms: Array[PackedScene] = []

# Modelos validados que poderão ser usados no caminho principal como BOSS.
var boss_templates: Array[GenTemplate] = []

# Cenas que fazem a ligação com a arena real do chefe.
var boss_link_rooms: Array[PackedScene] = []

# Modelos válidos para serem usados como terminal especial do boss.
var boss_link_templates: Array[GenTemplate] = []

# Cenas das salas de upgrade.
var upgrade_rooms: Array[PackedScene] = []

# Templates validados das salas de upgrade.
var upgrade_templates: Array[GenTemplate] = []

# Salas pequenas com exatamente 1 porta e PlayerSpawn1.
var start_templates: Array[GenTemplate] = []

# Salas pequenas com exatamente 1 porta.
var terminal_templates: Array[GenTemplate] = []

# Maior distância porta -> ponto do polígono entre os terminais.
var max_terminal_extent: float = 0.0

# Plano atual (somente dados).
var plan: Array[GenRoom] = []

var main_chain_ids: Array[int] = []

var search_steps: int = 0

# Estado do mundo instanciado.
var spawned_rooms: Array[Room] = []

var room_instances: Dictionary = {}

var room_ids: Dictionary = {}

var used_doors: Dictionary = {}

var map: Dictionary = {}

# Room -> PackedVector2Array (polígono X/Z global, do nó real)
var room_footprints: Dictionary = {}

var next_room_id: int = 0

var generated_root: Node3D = null
var _mapa_suspenso_para_boss: bool = false
var _mapa_visivel_anterior: bool = true
var _mapa_process_mode_anterior: Node.ProcessMode = Node.PROCESS_MODE_INHERIT

var player: CharacterBody3D = null

var _spawn_player_pendente: bool = false

var current_room: Room = null
const DOOR_HIGHLIGHTS = preload("res://Assets/Scripts/Systems/RoomConfig/3D/door_highlights.gd")
var _door_highlights: DOOR_HIGHLIGHTS = null

var room_check_timer: float = 0.0

# Estatísticas de debug
var _deepest_step: int = 0
var _fail_counts: Dictionary = {}
var _stat_overlap_rejections: int = 0
var _stat_min_overlap_depth: float = INF
var _last_branches_created: int = 0
var _last_loops_created: int = 0
var _last_visual_count: int = 0

var _branch_rooms_created: int = 0
var _seed_mapa_atual: int = 0
# ============================================================
# READY
# ============================================================

func _ready() -> void:

	#temporario
	print("[W3D] READY | Pausado: ", get_tree().paused)
	print("[W3D] Player Scene: ", player_scene)


	generated_root = Node3D.new()
	generated_root.name = "GeneratedMap"

	add_child(generated_root)

	_inicializar_destaques_portas()

	load_room_scenes()

	generate_world()


# ============================================================
# LOG
# ============================================================

func _log(message: String) -> void:

	if debug_log:
		print(message)

func _vlog(message: String) -> void:

	if debug_log and verbose_log:
		print(message)

func _banner(title: String) -> void:

	if not debug_log:
		return

	print("")
	print("========================================")
	print(title)
	print("========================================")

func _note_fail(phase: String) -> void:

	_fail_counts[phase] = int(_fail_counts.get(phase, 0)) + 1

func _reject(reason: String) -> bool:

	_log("MAPA INVÁLIDO")
	_log("MOTIVO: " + reason)

	return false

func _describe(room: GenRoom) -> String:

	return "%s#%d[%s]" % [
		room.room_type,
		room.id,
		room.template.path.get_file()
	]


# ============================================================
# RNG (usa SEMPRE o rng do gerador, para respeitar a seed)
# ============================================================

func _shuffle(items: Array) -> void:

	for i in range(items.size() - 1, 0, -1):

		var j: int = rng.randi_range(0, i)

		var temp: Variant = items[i]
		items[i] = items[j]
		items[j] = temp


# ============================================================
# CARREGAR CENAS E CRIAR TEMPLATES
# ============================================================

func load_room_scenes() -> void:

	large_rooms.clear()
	small_rooms.clear()
	boss_rooms.clear()
	boss_link_rooms.clear()
	upgrade_rooms.clear()
	upgrade_templates.clear()
	boss_link_templates.clear()
	boss_templates.clear()
	large_templates.clear()
	small_templates.clear()
	start_templates.clear()
	terminal_templates.clear()
	max_terminal_extent = 0.0

	var large_paths: PackedStringArray = _list_scene_paths(large_rooms_path)
	large_paths.sort()

	var small_paths: PackedStringArray = _list_scene_paths(small_rooms_path)
	small_paths.sort()

	for scene_path in large_paths:

		var scene: PackedScene = load(scene_path) as PackedScene

		if scene == null:
			continue

		large_rooms.append(scene)

		var template: GenTemplate = _build_template(scene, scene_path, true)

		if template != null and template.valid:
			large_templates.append(template)


	# --------------------------------------------------------
	# CARREGAR SALAS EXCLUSIVAS DO BOSS
	# --------------------------------------------------------

	var boss_paths: PackedStringArray = _list_scene_paths(boss_rooms_path)
	boss_paths.sort()

	for scene_path in boss_paths:

		var scene: PackedScene = load(scene_path) as PackedScene

		if scene == null:
			push_warning("Não foi possível carregar a sala de boss: " + scene_path)
			continue

		boss_rooms.append(scene)

		# Usa a mesma análise geométrica das salas grandes.
		var template: GenTemplate = _build_template(
			scene,
			scene_path,
			true
		)

		if template != null and template.valid:
			boss_templates.append(template)


	# --------------------------------------------------------
	# CARREGAR SALAS BOSS-LINK
	# --------------------------------------------------------

	var boss_link_paths: PackedStringArray = _list_scene_paths(
		boss_link_rooms_path
	)
	boss_link_paths.sort()

	for scene_path in boss_link_paths:

		var scene: PackedScene = load(scene_path) as PackedScene

		if scene == null:
			push_warning(
				"Não foi possível carregar a sala boss-link: "
				+ scene_path
			)
			continue

		boss_link_rooms.append(scene)

		var template: GenTemplate = _build_template(
			scene,
			scene_path,
			false
		)

		if template == null or not template.valid:
			continue

		# A sala de ligação deve ter exatamente uma porta.
		if template.door_count() != 1:
			push_warning(
				"Sala boss-link precisa ter exatamente 1 porta: "
				+ scene_path
			)
			continue

		boss_link_templates.append(template)

	# --------------------------------------------------------
	# CARREGAR SALAS DE UPGRADE
	# --------------------------------------------------------

	# Só carrega as cenas quando houver upgrades exigidos.
	if upgrade_room_count > 0:
		var upgrade_paths: PackedStringArray = _list_scene_paths(
			upgrade_rooms_path
		)

		upgrade_paths.sort()

		for scene_path in upgrade_paths:

			var scene: PackedScene = load(scene_path) as PackedScene

			if scene == null:
				push_warning(
		            "Não foi possível carregar a sala de upgrade: "
					+ scene_path
				)
				continue

			upgrade_rooms.append(scene)

			var template: GenTemplate = _build_template(
				scene,
				scene_path,
				false
			)

			if template == null or not template.valid:
				continue

			# Uma sala de upgrade precisa ter exatamente 1 porta.
			if template.door_count() != 1:
				push_warning(
					"Sala de upgrade precisa ter exatamente 1 porta: "
					+ scene_path
				)
				continue

			upgrade_templates.append(template)


	for scene_path in small_paths:

		var scene: PackedScene = load(scene_path) as PackedScene

		if scene == null:
			continue

		small_rooms.append(scene)

		var template: GenTemplate = _build_template(scene, scene_path, false)

		if template != null and template.valid:
			small_templates.append(template)

	for template in small_templates:

		if template.door_count() != 1:
			continue

		terminal_templates.append(template)

		if template.has_spawn:
			start_templates.append(template)

		max_terminal_extent = maxf(
			max_terminal_extent,
			_template_reach(template)
		)

	_banner("SALAS CARREGADAS")
	_log("Salas grandes: %d (válidas: %d)" % [large_rooms.size(), large_templates.size()])
	_log("Salas pequenas: %d (válidas: %d)" % [small_rooms.size(), small_templates.size()])
	_log("Salas boss: %d (válidas: %d)" % [
		boss_rooms.size(),
		boss_templates.size()
	])
	_log("Salas boss-link: %d (válidas com 1 porta: %d)" % [
		boss_link_rooms.size(),
		boss_link_templates.size()
	])
	_log("Salas de upgrade: %d (templates válidos: %d | exigidas: %d)" % [
	upgrade_rooms.size(),
	upgrade_templates.size(),
	upgrade_room_count
	])
	_log("Pequenas com 1 porta (terminais): %d | aptas a START: %d" % [
		terminal_templates.size(),
		start_templates.size()
	])

	if enforce_large_room_spacing:
		_log("Distância mínima entre salas grandes: %.2f" % _large_room_gap())


func _list_scene_paths(path: String) -> PackedStringArray:

	var result: PackedStringArray = PackedStringArray()

	var entries: PackedStringArray = ResourceLoader.list_directory(path)

	if entries.is_empty():
		push_error("Nenhum recurso encontrado ou não foi possível listar: " + path)
		return result

	for entry in entries:

		# Diretórios terminam com /
		if entry.ends_with("/"):
			var sub_path: String = path.path_join(
				entry.trim_suffix("/")
			)

			result.append_array(_list_scene_paths(sub_path))
			continue

		# Arquivos de cena
		var lower_name: String = entry.to_lower()

		if lower_name.ends_with(".tscn") or lower_name.ends_with(".scn"):
			result.append(path.path_join(entry))

	return result

func _build_template(
	scene: PackedScene,
	scene_path: String,
	is_large: bool
	) -> GenTemplate:

	var instance: Node = scene.instantiate()

	if instance == null:
		return null

	var room: Room = instance as Room

	if room == null:
		push_warning("Cena ignorada (a raiz não é Room): " + scene_path)
		instance.free()
		return null

	# Precisa estar na árvore para o _ready da Room rodar (como antes).
	generated_root.add_child(room)

	var template: GenTemplate = GenTemplate.new()

	template.scene = scene
	template.path = scene_path
	template.is_large = is_large
	template.connections = room.connections
	template.valid = true

	template.has_spawn = (
		room.get_node_or_null("SpawnPoints/PlayerSpawns/PlayerSpawn1") is Node3D
	)

	# --------------------------------------------------------
	# Portas (Room.connections é a fonte autoritativa)
	# --------------------------------------------------------

	var doors_node: Node = _get_doors_node(room)

	if doors_node == null:

		push_warning("Sala sem nó Doors: " + scene_path)
		template.valid = false

	for direction in DIRECTIONS:

		var flag: int = DIRECTION_FLAGS[direction]

		if (template.connections & flag) == 0:
			continue

		var marker: Marker3D = _find_marker(doors_node, direction)

		if marker == null:

			push_warning(
				"Sala " + scene_path + " possui conexão " + direction
				+ " mas não possui Marker3D correspondente."
			)

			template.valid = false
			continue

		var marker_xform: Transform3D = _transform_relative_to(marker, room)

		template.door_pos[direction] = marker_xform.origin
		template.door_dirs.append(direction)

	if template.door_dirs.is_empty():

		push_warning("Sala sem portas válidas: " + scene_path)
		template.valid = false

	# --------------------------------------------------------
	# Área física (CombatArea/CollisionShape3D) -> polígono X/Z
	# --------------------------------------------------------

	template.footprint = _room_footprint(room, false)

	if template.footprint.size() >= 3:

		var max_overhang_seen: float = 0.0

		for direction in template.door_dirs:

			var door_local_pos: Vector3 = template.door_pos[direction]
			var outward: Vector3 = DIRECTION_VECTORS[direction]

			var raw_overhang: float = _overhang(
				template.footprint,
				Vector2(door_local_pos.x, door_local_pos.z),
				Vector2(outward.x, outward.z)
			)

			if raw_overhang > MAX_DOOR_OVERHANG:

				push_warning(
					"Sala " + scene_path + ": a pegada passa " + str(snappedf(raw_overhang, 0.01))
					+ " do marcador " + direction + " (limite " + str(MAX_DOOR_OVERHANG)
					+ "). Revise a posição do marcador ou os meshes/shape dessa sala."
				)

			template.door_overhang[direction] = minf(raw_overhang, MAX_DOOR_OVERHANG)
			max_overhang_seen = maxf(max_overhang_seen, raw_overhang)

		var footprint_size: Vector2 = _polygon_bounds(template.footprint).size

		_log("  %s: pegada %.2f x %.2f | %d porta(s) | excesso máx. nas portas: %.2f | nós visuais usados: %d" % [
			scene_path.get_file(),
			footprint_size.x,
			footprint_size.y,
			template.door_count(),
			max_overhang_seen,
			_last_visual_count
		])

	if template.footprint.size() < 3:

		if prevent_room_overlap:

			push_warning(
				"Sala sem CombatArea/CollisionShape3D utilizável "
				+ "(impossível garantir ausência de overlap): " + scene_path
			)

			template.valid = false

	else:

		# Aviso de autoria: marcador "North" do lado errado da sala.
		var center: Vector2 = Vector2.ZERO

		for pt in template.footprint:
			center += pt

		center /= float(template.footprint.size())

		for direction in template.door_dirs:

			var door_local: Vector3 = template.door_pos[direction]
			var dir_vec: Vector3 = DIRECTION_VECTORS[direction]

			var offset: Vector2 = Vector2(door_local.x, door_local.z) - center

			if offset.dot(Vector2(dir_vec.x, dir_vec.z)) < 0.0:

				push_warning(
					"Sala " + scene_path + ": marcador " + direction
					+ " parece estar do lado oposto da sala."
				)

	generated_root.remove_child(room)
	room.free()

	return template

func _template_reach(template: GenTemplate) -> float:

	if template.door_dirs.is_empty():
		return 0.0

	var door_local: Vector3 = template.door_pos[template.door_dirs[0]]
	var door_2d: Vector2 = Vector2(door_local.x, door_local.z)

	var reach: float = 0.0

	for pt in template.footprint:
		reach = maxf(reach, pt.distance_to(door_2d))

	return reach


# ============================================================
# ACESSO AOS NÓS DA SALA
# ============================================================

func _get_doors_node(room: Room) -> Node:

	if room == null:
		return null

	var node: Node = room.get_node_or_null("Doors")

	if node == null:
		node = room.doors

	return node

func _find_marker(doors_node: Node, direction: String) -> Marker3D:

	if doors_node == null:
		return null

	if not DOOR_NODE_NAMES.has(direction):
		return null

	var possible_names: Array = DOOR_NODE_NAMES[direction]

	for node_name in possible_names:

		var node: Node = doors_node.get_node_or_null(NodePath(str(node_name)))

		if node is Marker3D:
			return node as Marker3D

	return null

func _get_combat_shapes(room: Room) -> Array[CollisionShape3D]:

	var result: Array[CollisionShape3D] = []

	if room == null:
		return result

	var combat_node: Node = room.get_node_or_null("CombatArea")

	if combat_node == null:
		combat_node = room.combat_area

	if combat_node == null:
		return result

	for child in combat_node.get_children():

		var shape_node: CollisionShape3D = child as CollisionShape3D

		if shape_node != null and shape_node.shape != null:
			result.append(shape_node)

	return result

# Transform de um nó relativo à raiz da sala (ignora o transform da raiz).
func _transform_relative_to(node: Node, root: Node) -> Transform3D:

	var result: Transform3D = Transform3D.IDENTITY

	var current: Node = node

	while current != null and current != root:

		if current is Node3D:
			result = (current as Node3D).transform * result

		current = current.get_parent()

	return result


# ============================================================
# GEOMETRIA: FORMA -> POLÍGONO X/Z
# ============================================================

func _shape_local_points(shape: Shape3D) -> Array[Vector3]:

	var result: Array[Vector3] = []

	if shape is ConvexPolygonShape3D:

		for pt in (shape as ConvexPolygonShape3D).points:
			result.append(pt)

		return result

	var box: AABB = AABB()

	if shape is BoxShape3D:

		var size_value: Vector3 = (shape as BoxShape3D).size
		box = AABB(-size_value * 0.5, size_value)

	else:

		var mesh: ArrayMesh = shape.get_debug_mesh()

		if mesh == null:
			return result

		box = mesh.get_aabb()

	for i in range(8):
		result.append(box.get_endpoint(i))

	return result

# Cantos (todos os 8 no caso de caixa) transformados e projetados em X/Z.
func _shape_points_xz(
	shape_node: CollisionShape3D,
	to_space: Transform3D
	) -> PackedVector2Array:

	var result: PackedVector2Array = PackedVector2Array()

	if shape_node == null or shape_node.shape == null:
		return result

	for local_point in _shape_local_points(shape_node.shape):

		var world_point: Vector3 = to_space * local_point

		result.append(Vector2(world_point.x, world_point.z))

	return result

func _convex_hull(points: PackedVector2Array) -> PackedVector2Array:

	if points.size() < 3:
		return PackedVector2Array()

	var hull: PackedVector2Array = Geometry2D.convex_hull(points)

	# Geometry2D.convex_hull devolve o polígono fechado (primeiro == último).
	if hull.size() > 1 and hull[0].is_equal_approx(hull[hull.size() - 1]):
		hull.remove_at(hull.size() - 1)

	return hull

func _transform_footprint(
	local_footprint: PackedVector2Array,
	xf: Transform3D
	) -> PackedVector2Array:

	var result: PackedVector2Array = PackedVector2Array()

	for pt in local_footprint:

		var world_point: Vector3 = xf * Vector3(pt.x, 0.0, pt.y)

		result.append(Vector2(world_point.x, world_point.z))

	return result


# Pegada X/Z da sala: CombatArea (+ meshes, conforme footprint_source)
# + padding. use_global=false -> espaço local da raiz (templates);
# use_global=true -> espaço global (nós já instanciados).
func _room_footprint(room: Room, use_global: bool) -> PackedVector2Array:

	var points: PackedVector2Array = PackedVector2Array()

	for shape_node in _get_combat_shapes(room):

		var shape_xform: Transform3D = _transform_relative_to(shape_node, room)

		if use_global:
			shape_xform = shape_node.global_transform

		points.append_array(_shape_points_xz(shape_node, shape_xform))

	_last_visual_count = 0

	if footprint_source == FootprintSource.COMBAT_AND_MESHES:

		var visuals: Array[Node3D] = []

		_collect_visuals(room, visuals)

		for visual in visuals:

			var box: AABB = _visual_aabb(visual)

			if box.size == Vector3.ZERO:
				continue

			var visual_xform: Transform3D = _transform_relative_to(visual, room)

			if use_global:
				visual_xform = visual.global_transform

			_last_visual_count += 1

			for i in range(8):

				var corner: Vector3 = visual_xform * box.get_endpoint(i)

				points.append(Vector2(corner.x, corner.z))

	var hull: PackedVector2Array = _convex_hull(points)

	if footprint_padding > 0.0 and hull.size() >= 3:
		hull = _inflate_polygon(hull, footprint_padding)

	return hull


# Nós visuais que contam para a pegada: qualquer GeometryInstance3D
# (MeshInstance3D, CSG, MultiMesh, Sprite3D...) e GridMap.
# Partículas, luzes e nós invisíveis não contam.
func _collect_visuals(node: Node, out: Array[Node3D]) -> void:

	for child in node.get_children():

		if child.is_in_group("footprint_ignore"):
			continue

		var visual: Node3D = child as Node3D

		if visual != null and visual.visible and _is_footprint_visual(visual):
			out.append(visual)

		_collect_visuals(child, out)


func _is_footprint_visual(node: Node) -> bool:

	if node is GPUParticles3D or node is CPUParticles3D:
		return false

	if node is GridMap:
		return true

	return node is GeometryInstance3D


# AABB local do nó visual (vazio = tamanho zero).
func _visual_aabb(node: Node3D) -> AABB:

	var grid: GridMap = node as GridMap

	if grid != null:

		var cells: Array[Vector3i] = grid.get_used_cells()

		if cells.is_empty():
			return AABB()

		var low: Vector3 = grid.map_to_local(cells[0])
		var high: Vector3 = low

		for cell in cells:

			var center: Vector3 = grid.map_to_local(cell)

			low = low.min(center)
			high = high.max(center)

		var half_cell: Vector3 = grid.cell_size * 0.5

		return AABB(low - half_cell, (high - low) + grid.cell_size)

	var geometry: GeometryInstance3D = node as GeometryInstance3D

	if geometry == null:
		return AABB()

	return geometry.get_aabb()


func _inflate_polygon(
	poly: PackedVector2Array,
	amount: float
	) -> PackedVector2Array:

	var points: PackedVector2Array = PackedVector2Array()

	for pt in poly:

		points.append(pt + Vector2(amount, amount))
		points.append(pt + Vector2(amount, -amount))
		points.append(pt + Vector2(-amount, amount))
		points.append(pt + Vector2(-amount, -amount))

	return _convex_hull(points)


# Quanto o polígono passa da porta, no sentido "para fora" (>= 0).
func _overhang(
	poly: PackedVector2Array,
	door_pos: Vector2,
	outward: Vector2
	) -> float:

	var result: float = 0.0

	for pt in poly:
		result = maxf(result, (pt - door_pos).dot(outward))

	return result


func _polygon_bounds(poly: PackedVector2Array) -> Rect2:

	if poly.is_empty():
		return Rect2()

	var min_pt: Vector2 = poly[0]
	var max_pt: Vector2 = poly[0]

	for pt in poly:

		min_pt.x = minf(min_pt.x, pt.x)
		min_pt.y = minf(min_pt.y, pt.y)
		max_pt.x = maxf(max_pt.x, pt.x)
		max_pt.y = maxf(max_pt.y, pt.y)

	return Rect2(min_pt, max_pt - min_pt)


# Distância real entre dois retângulos alinhados aos eixos X/Z.
#
# 0.0 = os retângulos se tocam ou se sobrepõem.
# Um valor positivo = espaço vazio entre eles.
#
# Usamos Rect2 aqui como uma camada conservadora de segurança: todas as
# salas só podem girar em múltiplos de 90 graus, então os bounds continuam
# alinhados aos eixos do mundo. A geometria SAT continua sendo usada para
# a validação exata do overlap.
func _bounds_gap(a: Rect2, b: Rect2) -> float:

	var a_right: float = a.position.x + a.size.x
	var a_bottom: float = a.position.y + a.size.y
	var b_right: float = b.position.x + b.size.x
	var b_bottom: float = b.position.y + b.size.y

	var gap_x: float = maxf(
		maxf(b.position.x - a_right, a.position.x - b_right),
		0.0
	)

	var gap_z: float = maxf(
		maxf(b.position.y - a_bottom, a.position.y - b_bottom),
		0.0
	)

	return Vector2(gap_x, gap_z).length()


# Descobre automaticamente quanto espaço equivale a "uma sala pequena".
#
# Só entram salas pequenas com 2+ portas, pois são elas que realmente
# funcionam como corredores entre salas grandes. Salas de 1 porta são
# terminais e não devem definir a distância do caminho principal.
func _automatic_large_room_gap() -> float:

	var largest_corridor_extent: float = 0.0

	for template in small_templates:

		if template.door_count() < 2:
			continue

		if template.footprint.size() < 3:
			continue

		var size: Vector2 = _polygon_bounds(
			template.footprint
		).size

		# Consideramos a maior dimensão do corredor.
		#
		# Isso cria aproximadamente um "corredor inteiro"
		# de distância entre salas grandes.
		var extent: float = maxf(
			size.x,
			size.y
		)

		largest_corridor_extent = maxf(
			largest_corridor_extent,
			extent
		)

	if largest_corridor_extent <= 0.001:
		return room_clearance

	return maxf(
		largest_corridor_extent,
		room_clearance
	)

# Retorna a distância mínima exigida entre duas salas grandes.
func _large_room_gap() -> float:

	if not enforce_large_room_spacing:
		return 0.0

	if large_room_min_gap > 0.0:
		return large_room_min_gap

	return _automatic_large_room_gap()


# Distância especial entre uma sala grande e uma sala pequena.
# 0 significa usar o room_clearance normal.
func _large_small_gap() -> float:

	if not enforce_large_small_spacing:
		return 0.0

	if large_small_min_gap > 0.0:
		return large_small_min_gap

	return room_clearance


# Retorna a distância mínima que o par precisa respeitar.
#
# IMPORTANTE:
# - salas diretamente conectadas NÃO entram nessa regra;
# - a conexão porta-a-porta é tratada separadamente pelo sistema de portas;
# - salas grandes/pequenas não conectadas usam large_small_min_gap;
# - duas grandes não conectadas usam large_room_min_gap;
# - os demais pares usam room_clearance.

func _required_spacing_between(
	room_a: GenRoom,
	room_b: GenRoom
	) -> float:

	if _are_linked(room_a.id, room_b.id):
		return 0.0

	var a_is_large: bool = room_a.template.is_large
	var b_is_large: bool = room_b.template.is_large

	# Grande <-> Grande
	if a_is_large and b_is_large:
		return _large_room_gap()

	# Grande <-> Pequena
	if a_is_large != b_is_large:
		return _large_small_gap()

	# Pequena <-> Pequena
	return small_room_min_gap

func _spacing_is_valid(room_a: GenRoom, room_b_bounds: Rect2, required_gap: float) -> bool:

	if required_gap <= 0.0:
		return true

	return _bounds_gap(room_a.bounds, room_b_bounds) + 0.001 >= required_gap


# Verifica o espaçamento de uma sala nova contra uma sala existente.
func _placement_respects_spacing(
	new_template: GenTemplate,
	new_bounds: Rect2,
	other: GenRoom
	) -> bool:

	# Uma conexão porta-a-porta precisa encostar fisicamente.
	# O chamador trata isso usando parent_id; aqui só analisamos pares
	# que NÃO são diretamente ligados.
	if new_template == null or other.template == null:
		return true

	var a_large: bool = new_template.is_large
	var b_large: bool = other.template.is_large
	var required_gap: float = 0.0

	if a_large and b_large:
		required_gap = _large_room_gap()
	elif a_large != b_large:
		required_gap = _large_small_gap()
	else:
		required_gap = room_clearance

	if required_gap <= 0.0:
		return true

	return _bounds_gap(other.bounds, new_bounds) + 0.001 >= required_gap


# ============================================================
# GEOMETRIA: SAT (Separating Axis Theorem) EM POLÍGONOS CONVEXOS
# ============================================================
#
# Retorna a MENOR sobreposição entre os eixos de separação:
#   <= 0  -> existe um eixo que separa (ou apenas encosta): sem overlap
#   >  0  -> profundidade de penetração (MTV). Overlap real quando
#            esse valor ultrapassa collision_inset.
# Exato para qualquer rotação (não é aproximação por Rect2).

func _project_polygon(poly: PackedVector2Array, axis: Vector2) -> Vector2:

	var low: float = INF
	var high: float = -INF

	for pt in poly:

		var d: float = pt.dot(axis)

		low = minf(low, d)
		high = maxf(high, d)

	return Vector2(low, high)

func _polygon_penetration(
	poly_a: PackedVector2Array,
	poly_b: PackedVector2Array
	) -> float:

	if poly_a.size() < 3 or poly_b.size() < 3:
		return -1.0

	var min_overlap: float = INF

	for poly_index in range(2):

		var poly: PackedVector2Array = poly_a

		if poly_index == 1:
			poly = poly_b

		for i in range(poly.size()):

			var edge: Vector2 = (
				poly[(i + 1) % poly.size()] - poly[i]
			)

			if edge.length_squared() < 0.000001:
				continue

			var axis: Vector2 = Vector2(
				-edge.y,
				edge.x
			).normalized()

			var range_a: Vector2 = _project_polygon(
				poly_a,
				axis
			)

			var range_b: Vector2 = _project_polygon(
				poly_b,
				axis
			)

			var move_a: float = range_a.y - range_b.x
			var move_b: float = range_b.y - range_a.x

			var overlap: float = minf(
				move_a,
				move_b
			)

			if overlap <= 0.0:
				return overlap

			min_overlap = minf(
				min_overlap,
				overlap
			)

	return min_overlap
	
# Retorna o id da sala planejada que colide com o polígono, ou -1.
#
# parent_id / parent_allowance: a sala à qual estamos conectando pode
# se interpenetrar com a nova exatamente na região da porta (soma do
# "excesso" das duas pegadas além dos marcadores). Todas as outras
# salas só toleram collision_inset.

# ============================================================
# OVERLAP ESTRITO (ZERO TOLERÂNCIA PARA SALAS NÃO LIGADAS)
# ============================================================

func _find_overlap(
	footprint: PackedVector2Array,
	track: bool,
	parent_id: int,
	parent_allowed_depth: float,
	extra_allowances: Dictionary = {}
	) -> int:

	if footprint.size() < 3:
		return -1

	var bounds: Rect2 = _polygon_bounds(footprint)

	for other in plan:

		# A sala-pai é avaliada pelo encaixe das portas.
		if other.id == parent_id:
			continue

		if other.footprint.size() < 3:
			continue

		var is_extra_link: bool = extra_allowances.has(other.id)

		var broad_margin: float = 0.05

		if is_extra_link:
			broad_margin = maxf(
				broad_margin,
				float(extra_allowances[other.id])
			)

		if not bounds.grow(broad_margin).intersects(other.bounds):
			continue

		var depth: float = _polygon_penetration(
			footprint,
			other.footprint
		)

		# ====================================================
		# MODO FLEXÍVEL
		# Mesmo com Prevent Room Overlap desativado,
		# impede sobreposições significativas.
		# ====================================================

		if not prevent_room_overlap:

			# Uma ligação adicional permitida mantém sua
			# tolerância específica.
			if is_extra_link:

				var extra_limit: float = float(
					extra_allowances[other.id]
				)

				if depth > extra_limit:
					return other.id

				continue

			var area: float = _polygon_intersection_area(
				footprint,
				other.footprint
			)

			var excessive_area: bool = (
				area > UNLINKED_OVERLAP_AREA_TOLERANCE
			)

			var excessive_depth: bool = (
				depth > UNLINKED_OVERLAP_DEPTH_LIMIT
			)

			if excessive_area or excessive_depth:

				if track:
					_stat_overlap_rejections += 1

					_log(
						"    OVERLAP REJEITADO com %s"
						% _describe(other)
					)

					_log(
						"      área=%.4f | penetração=%.4f"
						% [area, depth]
					)

				return other.id

			continue

		# ====================================================
		# MODO ESTRITO
		# Preserva a verificação configurada anteriormente.
		# ====================================================

		var allowed_depth: float = collision_inset

		if is_extra_link:
			allowed_depth = float(
				extra_allowances[other.id]
			)

		if depth > allowed_depth:

			if track:
				_stat_overlap_rejections += 1

				_vlog(
					"    OVERLAP REJEITADO com %s | medida %.3f | limite %.3f"
					% [
						_describe(other),
						depth,
						allowed_depth
					]
				)

			return other.id

	return -1

# ============================================================
# GERAR MUNDO
# ============================================================

func _persist_map_seed(seed_value: int) -> void:

	if not Global.save_data.has("run"):
		Global.save_data["run"] = {}

	if typeof(Global.save_data["run"]) != TYPE_DICTIONARY:
		Global.save_data["run"] = {}

	# Guarda a seed na memória, junto dos dados da partida.
	Global.save_data["run"]["seed"] = seed_value

	# Persiste os dados no slot atual.
	if Global.current_slot < 0:
		push_warning(
			"Seed gerada, mas nenhum slot válido foi selecionado."
		)
		return

	SaveManager.salvar(Global.current_slot)

	print(
		"Seed do mapa salva: ",
		Global.save_data["run"]["seed"]
	)

func generate_world() -> void:
	clear_generation()

	if not _preflight():
		LoadingScreen.ocultar()
		return

	_banner("INICIANDO GERAÇÃO DO MAPA")

	_fail_counts.clear()
	_stat_overlap_rejections = 0
	_stat_min_overlap_depth = INF

	# ============================================================
	# LEITURA DA SEED SALVA
	# ============================================================

	var run_data: Dictionary = Global.save_data.get("run", {})
	var seed_salva: int = str(run_data.get("seed", "0")).to_int()

	# Seed diferente de zero indica que existe uma seed salva.
	var restaurando_mapa: bool = seed_salva != 0

	var fallback_plan: Array[GenRoom] = []
	var fallback_shortfall: int = 1000000
	var fallback_seed: int = 0

	# Com seed salva, repetir a mesma tentativa não muda o resultado.
	# Para uma partida nova, mantemos todas as tentativas configuradas.
	var total_tentativas: int = (
		1 if restaurando_mapa else generation_attempts
	)

	if restaurando_mapa:
		_log("RESTAURANDO MAPA SALVO. Seed: %d" % seed_salva)
	else:
		_log("PARTIDA NOVA. Gerando um mapa.")

	# ============================================================
	# TENTATIVAS DE GERAÇÃO
	# ============================================================

	for attempt in range(total_tentativas):
		var started_at: int = Time.get_ticks_msec()
		var attempt_seed: int

		if restaurando_mapa:
			# A seed salva é usada em todas as tentativas.
			attempt_seed = seed_salva
		elif use_random_seed:
			rng.randomize()
			attempt_seed = rng.seed
		else:
			attempt_seed = random_seed + attempt

		rng.seed = attempt_seed

		_banner("TENTATIVA %d/%d" % [
			attempt + 1,
			total_tentativas
		])

		_log("Seed da tentativa: %d" % attempt_seed)

		_reset_plan_state()

		var shortfall: int = _plan_attempt()

		_log("Tentativa levou %d ms" % (
			Time.get_ticks_msec() - started_at
		))

		if shortfall < 0:
			_log("Tentativa rejeitada pelo planejamento.")
			continue

		# ========================================================
		# MAPA COMPLETO
		# ========================================================

		if shortfall == 0:

			if _finalize_plan(plan, attempt_seed):

				if not restaurando_mapa:
					_persist_map_seed(attempt_seed)

				_log(
					"Mapa gerado com sucesso. Seed: %d"
					% attempt_seed
				)

				return

			_note_fail("instanciacao")
			continue

		# ========================================================
		# GUARDA O MELHOR MAPA RESERVA
		# ========================================================

		_log(
			"Mapa válido, mas faltaram %d branch(es)."
			% shortfall
		)

		if shortfall < fallback_shortfall:
			fallback_shortfall = shortfall
			fallback_plan = _copy_plan(plan)
			fallback_seed = attempt_seed

	# ============================================================
	# TENTA UTILIZAR O MAPA RESERVA
	# ============================================================

	if not fallback_plan.is_empty():
		_banner(
			"USANDO MAPA RESERVA (faltam %d branch(es))"
			% fallback_shortfall
		)

		push_warning(
			"Nenhuma tentativa atingiu branch_count="
			+ str(branch_count)
			+ ". Usando o melhor mapa válido encontrado. Faltam "
			+ str(fallback_shortfall)
			+ " branch(es)."
		)

		if _finalize_plan(fallback_plan, fallback_seed):

			if not restaurando_mapa:
				_persist_map_seed(fallback_seed)

			_log("Mapa reserva gerado. Seed: %d" % fallback_seed)
			return

	# ============================================================
	# FALHA TOTAL
	# ============================================================

	if restaurando_mapa:
		push_error(
			"Não foi possível reconstruir o mapa salvo com a seed: "
			+ str(seed_salva)
			+ ". A seed salva foi preservada."
		)
		LoadingScreen.ocultar()
		return

	_report_total_failure()
	LoadingScreen.ocultar()

func _report_total_failure() -> void:

	var details: String = ""

	for phase in _fail_counts.keys():
		details += " [%s: %d]" % [str(phase), int(_fail_counts[phase])]

	var hint: String = ""

	if _stat_overlap_rejections > 0 and _stat_min_overlap_depth < INF:

		hint = (
			" Overlaps rejeitados: " + str(_stat_overlap_rejections)
			+ " | menor penetração rejeitada: "
			+ str(snappedf(_stat_min_overlap_depth, 0.001))
			+ ". Se as portas apenas encostam (paredes/CombatArea se tocando), "
			+ "aumente collision_inset; se o espaço está apertado, reduza room_clearance."
		)

	push_error(
		"Não foi possível gerar um mapa válido após "
		+ str(generation_attempts) + " tentativas. Falhas por fase:"
		+ details + "." + hint
	)

func _preflight() -> bool:

	var ok: bool = true

	if large_templates.is_empty():
		push_error("Nenhuma sala grande válida foi encontrada.")
		ok = false
	
	if boss_templates.is_empty():
		push_error(
			"Nenhuma sala de boss válida foi encontrada na pasta: "
			+ boss_rooms_path
		)
		ok = false

	if small_templates.is_empty():
		push_error("Nenhuma sala pequena válida foi encontrada.")
		ok = false

	if not ok:
		return false

	if corridor_room_count < main_room_count + 1:

		push_error(
			"corridor_room_count precisa ser pelo menos "
			+ str(main_room_count + 1)
			+ " (main_room_count + boss): é necessária ao menos uma sala "
			+ "pequena antes de cada sala grande."
		)

		ok = false

	if start_templates.is_empty():

		push_error(
			"Nenhuma sala pequena com exatamente 1 porta e "
			+ "SpawnPoints/PlayerSpawns/PlayerSpawn1 para o START."
		)

		ok = false

	if terminal_templates.is_empty():

		push_error(
			"Nenhuma sala pequena com exatamente 1 porta para fechar portas."
		)

		ok = false

	if _count_templates_with_min_doors(small_templates, 2) == 0:

		push_error("Nenhuma sala pequena com 2+ portas para os corredores.")
		ok = false

	if _count_templates_with_min_doors(large_templates, 2) == 0:

		push_error("Nenhuma sala grande com 2+ portas para as salas MAIN.")
		ok = false
		
	if boss_link_templates.is_empty():
		push_error(
			"Nenhuma sala boss-link válida com exatamente "
			+ "1 porta foi encontrada na pasta: "
			+ boss_link_rooms_path
		)
		ok = false
	if upgrade_room_count > 0 and upgrade_templates.is_empty():
		push_error(
			"Existem salas de upgrade obrigatórias, mas nenhuma cena "
			+ "válida com exatamente 1 porta foi encontrada na pasta: "
			+ upgrade_rooms_path
		)

		ok = false

	return ok


func _count_templates_with_min_doors(
	pool: Array[GenTemplate],
	min_doors: int
	) -> int:

	var count: int = 0

	for template in pool:

		if template.door_count() >= min_doors:
			count += 1

	return count

func _reset_plan_state() -> void:
	plan.clear()
	main_chain_ids.clear()
	search_steps = 0
	_deepest_step = 0
	_last_branches_created = 0
	_last_loops_created = 0
	_branch_rooms_created = 0

func _copy_plan(source: Array[GenRoom]) -> Array[GenRoom]:

	var result: Array[GenRoom] = []

	for item in source:
		result.append(item)

	return result


var boss_room: Node3D
func criar_sala_boss() -> void:
	if boss_room_scene == null:
		push_error("Cena da sala do boss não configurada.")
		return

	boss_room = boss_room_scene.instantiate()
	add_child(boss_room)

	# Coloca a sala longe do mapa procedural.
	boss_room.global_position = Vector3(200, 0, 0)

# ============================================================
# UMA TENTATIVA DE PLANEJAMENTO
# Retorna -1 se falhou; senão o número de branches que faltaram.
# ============================================================

# Executa uma tentativa completa: START -> caminho principal -> branches ->
# loops -> fechamento -> validação. Retorna quantos branches faltaram.
func _required_branch_count() -> int:
	return maxi(branch_count, upgrade_room_count)

func _plan_attempt() -> int:
	if not _plan_start():
		_note_fail("start")
		return -1

	if not _plan_main_path():
		_note_fail("caminho_principal")
		return -1

	# Cria quantas ramificações forem possíveis.
	# Mesmo se faltar alguma, o plano ainda precisa ser
	# fechado e validado antes de poder ser usado como reserva.
	var branches_created: int = _plan_branches()
	_last_branches_created = branches_created

	var branches_missing: int = maxi(
		_required_branch_count() - branches_created,
		0
	)

	if branches_missing > 0:
		_log(
			"Ramificações incompletas: %d/%d. Tentando finalizar um mapa válido."
			% [branches_created, branch_count]
		)

	# Tenta criar loops mesmo quando faltaram ramificações.
	var loops_created: int = _plan_loops()
	_last_loops_created = loops_created

	_log(
		"Branches: %d/%d | Loops: %d/%d"
		% [
			branches_created,
			branch_count,
			loops_created,
			loop_count
		]
	)

	# Nenhum plano pode ser usado como reserva sem fechar
	# as portas restantes e passar pelas validações.
# PRIMEIRA TENTATIVA: preservar o mapa completo.
	if not _plan_seal():

		_log(
			"FECHAMENTO FALHOU. "
			+ "Tentando recuperar o mapa sem ramificações e loops opcionais."
		)

		# Remove apenas o conteúdo opcional.
		_discard_optional_topology()

		# Atualiza as estatísticas do mapa recuperado.
		branches_created = 0
		branches_missing = _required_branch_count()
		loops_created = 0

		_last_branches_created = 0
		_last_loops_created = 0
		_branch_rooms_created = 0

		_log(
			"RECUPERAÇÃO: caminho principal preservado. "
			+ "Ramificações e loops opcionais removidos."
		)

		# SEGUNDA TENTATIVA: fechar o caminho principal.
		if not _plan_seal():

			_note_fail("fechamento_caminho_principal")
			_log(
				"FALHA: nem o caminho principal pôde ser fechado."
			)

			return -1

	if not _validate_plan():
		_note_fail("validacao")
		return -1

	# Um valor positivo indica quantas ramificações faltaram.
	# O mapa, porém, já está fechado e validado.
	return branches_missing


# ============================================================
# PLANEJAMENTO: PRIMITIVAS
# ============================================================

func _free_dirs(room: GenRoom) -> Array[String]:

	var result: Array[String] = []

	for direction in room.template.door_dirs:

		if not room.neighbors.has(direction):
			result.append(direction)

	return result

func _ordered_branch_directions(
	room: GenRoom,
	ignored_room_id: int = -1
	) -> Array[String]:

	var directions: Array[String] = _free_dirs(room)
	var ranked: Array[Dictionary] = []

	# Calcula a distância usada para avaliar o espaço à frente.
	var largest_extent: float = 100.0

	for template in small_templates:
		if template.footprint.size() < 3:
			continue

		var template_size: Vector2 = _polygon_bounds(
			template.footprint
		).size

		largest_extent = maxf(
			largest_extent,
			maxf(template_size.x, template_size.y)
		)

	var lookahead: float = largest_extent * 2.5

	# Avalia cada porta disponível.
	for direction in directions:

		var door_pos: Vector3 = _door_world_pos(room, direction)
		var outward: Vector3 = _door_world_dir(room, direction)

		var origin_2d: Vector2 = Vector2(
			door_pos.x,
			door_pos.z
		)

		var outward_2d: Vector2 = Vector2(
			outward.x,
			outward.z
		).normalized()

		var score: float = rng.randf_range(-0.01, 0.01)

		for other in plan:

			if (
				other.id == room.id
				or other.id == ignored_room_id
			):
				continue

			var other_center: Vector2 = other.bounds.get_center()
			var delta: Vector2 = other_center - origin_2d
			var forward: float = delta.dot(outward_2d)

			if forward <= 0.0 or forward >= lookahead:
				continue

			var lateral: float = absf(
				delta.cross(outward_2d)
			)

			var other_extent: float = maxf(
				other.bounds.size.x,
				other.bounds.size.y
			)

			var influence_radius: float = (
				lookahead * 0.35 + other_extent
			) * 0.5

			if lateral < influence_radius:

				var lateral_block: float = 1.0 - (
					lateral / maxf(influence_radius, 1.0)
				)

				var forward_block: float = (
					1.0 - forward / lookahead
				)

				score -= (
					lateral_block
					* forward_block
					* 100.0
				)

		ranked.append({
			"direction": direction,
			"score": score
		})

	# Tenta primeiro as direções com mais espaço livre.
	ranked.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["score"]) > float(b["score"])
	)

	var result: Array[String] = []

	for item in ranked:
		result.append(str(item["direction"]))

	return result

func _plan_free_door_count() -> int:

	var count: int = 0

	for room in plan:
		count += _free_dirs(room).size()

	return count

func _are_linked(id_a: int, id_b: int) -> bool:

	var room_a: GenRoom = plan[id_a]

	for key in room_a.neighbors.keys():

		if int(room_a.neighbors[key]) == id_b:
			return true

	return false

func _link_rooms(
	room_a: GenRoom,
	dir_a: String,
	room_b: GenRoom,
	dir_b: String,
	is_loop: bool
	) -> void:

	room_a.neighbors[dir_a] = room_b.id
	room_a.neighbor_doors[dir_a] = dir_b

	room_b.neighbors[dir_b] = room_a.id
	room_b.neighbor_doors[dir_b] = dir_a

	if is_loop:
		room_a.loop_links[dir_a] = true
		room_b.loop_links[dir_b] = true

func _template_overhang(template: GenTemplate, direction: String) -> float:

	return float(template.door_overhang.get(direction, 0.0))


# Penetração permitida entre duas salas LIGADAS entre si (região da porta).
func _link_allowance(room_a: GenRoom, room_b: GenRoom) -> float:

	var best: float = 0.0

	for key in room_a.neighbors.keys():

		if int(room_a.neighbors[key]) != room_b.id:
			continue

		var dir_a: String = str(key)
		var dir_b: String = str(room_a.neighbor_doors[key])

		best = maxf(
			best,
			_template_overhang(room_a.template, dir_a)
			+ _template_overhang(room_b.template, dir_b)
		)

	return best


# Limite de "penetração" aceito entre duas salas do plano.
# Ligadas: só a região da porta. Não ligadas: precisam respeitar room_clearance.
func _pair_limit(room_a: GenRoom, room_b: GenRoom) -> float:
	if _are_linked(room_a.id, room_b.id):
		for key in room_a.neighbors.keys():
			if int(room_a.neighbors[key]) == room_b.id:
				if room_a.loop_links.has(key):
					return collision_inset
		return collision_inset + _link_allowance(room_a, room_b)

	# CORREÇÃO: Salas não ligadas têm tolerância estrita de overlap (collision_inset),
	# evitando cálculos negativos incorretos com o room_clearance.
	return 0.0

func _door_world_pos(room: GenRoom, direction: String) -> Vector3:

	var local_pos: Vector3 = room.template.door_pos[direction]

	return room.xform * local_pos

func _door_world_dir(room: GenRoom, direction: String) -> Vector3:

	var local_dir: Vector3 = DIRECTION_VECTORS[direction]

	return (room.xform.basis * local_dir).normalized()


# Quantos giros de 90° em Y levam template_dir até target_dir (ou -1).
func _find_quarter_turns(template_dir: Vector3, target_dir: Vector3) -> int:

	for turns in range(4):

		var rotated: Vector3 = (
			Basis(Vector3.UP, float(turns) * PI * 0.5) * template_dir
		)

		if rotated.dot(target_dir) > 0.99:
			return turns

	return -1


# ------------------------------------------------------------
# Calcula e VALIDA (portas + overlap) uma posição possível.
# Não altera o plano. Retorna null se a posição é inválida.
# ------------------------------------------------------------

# ============================================================
# AVALIAÇÃO DE POSICIONAMENTO COM DETECÇÃO TOLERANTE DE BRANCHES
# ============================================================

func _evaluate_placement(
	parent: GenRoom,
	parent_dir: String,
	template: GenTemplate,
	new_dir: String,
	track: bool,
	skip_unlinked_overlap_check: bool = false
	) -> GenCandidate:

	if parent == null or template == null:
		return null

	if not parent.template.door_pos.has(parent_dir):
		return null

	if not template.door_pos.has(new_dir):
		return null

	var parent_door_pos: Vector3 = _door_world_pos(
		parent,
		parent_dir
	)

	var parent_door_dir: Vector3 = _door_world_dir(
		parent,
		parent_dir
	)

	var new_local_dir: Vector3 = DIRECTION_VECTORS[new_dir]

	var new_basis: Basis = Basis.IDENTITY

	if not allow_room_rotation:

		var expected_dir: Vector3 = -parent_door_dir

		if new_local_dir.dot(expected_dir) < 0.99:

			if track:
				_vlog(
					"    PORTA INCOMPATÍVEL SEM ROTAÇÃO: "
					+ parent_dir
					+ " -> "
					+ new_dir
				)

			return null

	else:

		var turns: int = _find_quarter_turns(
			new_local_dir,
			-parent_door_dir
		)

		if turns < 0:
			return null

		new_basis = Basis(
			Vector3.UP,
			float(turns) * PI * 0.5
		)

	var new_door_local: Vector3 = template.door_pos[new_dir]
	var rotated_door: Vector3 = new_basis * new_door_local

	var new_origin: Vector3 = Vector3(
		parent_door_pos.x - rotated_door.x,
		parent.xform.origin.y,
		parent_door_pos.z - rotated_door.z
	)

	var xf: Transform3D = Transform3D(
		new_basis,
		new_origin
	)

	var placed_door: Vector3 = xf * new_door_local

	var misalignment: float = Vector2(
		placed_door.x - parent_door_pos.x,
		placed_door.z - parent_door_pos.z
	).length()

	if misalignment > DOOR_ALIGNMENT_EPSILON:

		if track:
			_vlog(
				"    PORTA DESALINHADA: %.4f"
				% misalignment
			)

		return null

	var footprint: PackedVector2Array = _transform_footprint(
		template.footprint,
		xf
	)

	if footprint.size() < 3:
		return null

	var new_bounds: Rect2 = _polygon_bounds(footprint)

	# O auto-link permanece desativado durante o posicionamento.
	var detected_extra_links: Array = []

	# ========================================================
	# ESPAÇAMENTO
	# ========================================================

	for other in plan:

		if other.id == parent.id:
			continue

		# Terminais não obedecem ao espaçamento mínimo
		# entre salas; sua colisão será verificada abaixo.
		if (
			template in terminal_templates
			or template in boss_link_templates
		):
			continue

		var required_gap: float = 0.0

		var new_is_large: bool = template.is_large
		var other_is_large: bool = other.template.is_large

		if new_is_large and other_is_large:
			required_gap = _large_room_gap()

		elif new_is_large != other_is_large:
			required_gap = _large_small_gap()

		else:
			required_gap = small_room_min_gap

		if required_gap <= 0.0:
			continue

		var actual_gap: float = _bounds_gap(
			other.bounds,
			new_bounds
		)

		if actual_gap + 0.001 < required_gap:

			if track:
				_stat_overlap_rejections += 1

				_vlog(
					"    ESPAÇAMENTO REJEITADO com %s | gap %.3f | mínimo %.3f"
					% [
						_describe(other),
						actual_gap,
						required_gap
					]
				)

			return null

	# ========================================================
	# OVERLAP REAL
	# ========================================================

	var connection_allowance: float = (
		_template_overhang(parent.template, parent_dir)
		+ _template_overhang(template, new_dir)
	)

	var extra_allowances: Dictionary = {}

	for link in detected_extra_links:
		var other_r: GenRoom = link["other_room"]
		extra_allowances[other_r.id] = collision_inset

	if skip_unlinked_overlap_check:

		# Para terminais, preserva a verificação da sala-pai,
		# mas deixa as salas não conectadas para
		# _terminal_candidate_is_clear().

		if prevent_room_overlap and parent.footprint.size() >= 3:

			var parent_penetration: float = _polygon_penetration(
				footprint,
				parent.footprint
			)

			var allowed_parent_overlap: float = (
				collision_inset + connection_allowance
			)

			if parent_penetration > allowed_parent_overlap:

				if track:
					_vlog(
						"    TERMINAL REJEITADO: colisão com a sala-pai | penetração=%.4f | máximo=%.4f"
						% [
							parent_penetration,
							allowed_parent_overlap
						]
					)

				return null

	else:

		# Para todas as outras salas, mantém a verificação original.
		var overlap_id: int = _find_overlap(
			footprint,
			track,
			parent.id,
			collision_inset + connection_allowance,
			extra_allowances
		)

		if overlap_id >= 0:
			return null

	# ========================================================
	# RESULTADO
	# ========================================================

	var candidate: GenCandidate = GenCandidate.new()

	candidate.template = template
	candidate.parent_dir = parent_dir
	candidate.new_dir = new_dir
	candidate.xform = xf
	candidate.footprint = footprint
	candidate.extra_links = detected_extra_links

	return candidate

# Todas as posições válidas (sala x porta do pai x porta da nova).
func _collect_candidates(
	parent: GenRoom,
	pool: Array[GenTemplate],
	min_doors: int,
	max_doors: int,
	limit: int,
	only_parent_dir: String,
	skip_unlinked_overlap_check: bool = false
	) -> Array[GenCandidate]:

	var all_candidates: Array[GenCandidate] = []

	for parent_dir in _free_dirs(parent):

		if (
			only_parent_dir != ""
			and parent_dir != only_parent_dir
		):
			continue

		for template in pool:

			if template.door_count() < min_doors:
				continue

			if (
				max_doors > 0
				and template.door_count() > max_doors
			):
				continue

			for new_dir in template.door_dirs:

				var candidate: GenCandidate = _evaluate_placement(
					parent,
					parent_dir,
					template,
					new_dir,
					true,
					skip_unlinked_overlap_check
				)

				if candidate != null:
					all_candidates.append(candidate)

	if all_candidates.is_empty():
		return []

	# ========================================================
	# PONTUAÇÃO
	# ========================================================

	var scored: Array[Dictionary] = []

	for candidate in all_candidates:

		var score: float = _score_candidate(
			parent,
			candidate
		)

		scored.append({
			"candidate": candidate,
			"score": score
		})

	# Ordena do melhor para o pior.
	scored.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["score"]) > float(b["score"])
	)

	var result: Array[GenCandidate] = []

	for item in scored:

		if result.size() >= limit:
			break

		result.append(
			item["candidate"] as GenCandidate
		)

	return result

func _score_candidate(
	parent: GenRoom,
	candidate: GenCandidate
	) -> float:

	if parent == null or candidate == null:
		return -INF

	var score: float = 0.0

	var candidate_center: Vector2 = Vector2(
		candidate.xform.origin.x,
		candidate.xform.origin.z
	)

	# ========================================================
	# PROXIMIDADE DO MAPA
	# ========================================================

	var nearest_distance: float = INF
	var nearby_rooms: int = 0

	for other in plan:

		if other.id == parent.id:
			continue

		var other_center: Vector2 = Vector2(
			other.xform.origin.x,
			other.xform.origin.z
		)

		var distance: float = candidate_center.distance_to(
			other_center
		)

		nearest_distance = minf(
			nearest_distance,
			distance
		)

		# Salas próximas aumentam a sensação de aglomerado.
		if distance < 900.0:
			nearby_rooms += 1

	# Quanto mais perto das outras salas, melhor.
	if nearest_distance < INF:
		score += proximity_preference * (
			1.0 / maxf(nearest_distance, 1.0)
		) * 100.0

	score += float(nearby_rooms) * cluster_strength

	# ========================================================
	# PREFERÊNCIA POR CURVAS
	# ========================================================

	# Descobrimos para qual lado a nova sala está indo.
	var parent_direction: Vector3 = _door_world_dir(
		parent,
		candidate.parent_dir
	)

	var new_direction: Vector3 = (
		candidate.xform.basis
		* DIRECTION_VECTORS[candidate.new_dir]
	).normalized()

	# Se possível, incentivamos mudanças de direção.
	#
	# Sem rotação, isso naturalmente cria caminhos menos lineares.
	if absf(parent_direction.dot(new_direction)) < 0.5:
		score += turn_preference

	# ========================================================
	# PEQUENA ALEATORIEDADE
	# ========================================================

	score += rng.randf_range(
		0.0,
		randomness_preference
	)

	return score

# Só chamar depois de a posição ter sido validada.
func _commit_candidate(
	parent: GenRoom,
	candidate: GenCandidate,
	room_type: String
	) -> GenRoom:

	var room: GenRoom = GenRoom.new()
	room.id = plan.size()
	room.template = candidate.template
	room.room_type = room_type
	room.xform = candidate.xform
	room.footprint = candidate.footprint
	room.bounds = _polygon_bounds(candidate.footprint)

	plan.append(room)

	# Link principal com o pai
	_link_rooms(
		parent,
		candidate.parent_dir,
		room,
		candidate.new_dir,
		false
	)

	# Efetiva conexões extras (fecha loops e costura o labirinto organicamente)
	for link_info in candidate.extra_links:
		var target_room: GenRoom = link_info["other_room"]
		var target_dir: String = link_info["other_dir"]
		var my_dir: String = link_info["candidate_dir"]

		if not room.neighbors.has(my_dir) and not target_room.neighbors.has(target_dir):
			_link_rooms(
				room,
				my_dir,
				target_room,
				target_dir,
				true # Marca como link secundário/loop
			)

	return room

# Desfaz o último commit (backtracking em pilha).
func _uncommit_last(room: GenRoom) -> void:

	if plan.is_empty() or plan[plan.size() - 1] != room:

		push_error("_uncommit_last: a sala não é a última do plano.")
		return

	for key in room.neighbors.keys():

		var other: GenRoom = plan[int(room.neighbors[key])]
		var other_dir: String = str(room.neighbor_doors[key])

		other.neighbors.erase(other_dir)
		other.neighbor_doors.erase(other_dir)
		other.loop_links.erase(other_dir)

	plan.remove_at(plan.size() - 1)

# Remove as salas opcionais caso impeçam o fechamento do mapa.
# Preserva integralmente o caminho principal.
func _discard_optional_topology() -> void:

	# As salas opcionais são adicionadas depois do caminho principal.
	# Desfaz seus commits na ordem inversa.
	while not plan.is_empty():

		var last_room: GenRoom = plan[plan.size() - 1]

		if main_chain_ids.has(last_room.id):
			break

		_uncommit_last(last_room)

	# Remove loops diretos que possam ter sido criados
	# entre salas do próprio caminho principal.
	for room_id in main_chain_ids:

		if room_id < 0 or room_id >= plan.size():
			continue

		var room: GenRoom = plan[room_id]
		var loop_directions: Array = room.loop_links.keys()

		for direction_value in loop_directions:

			var direction: String = str(direction_value)

			if not room.neighbors.has(direction):
				room.loop_links.erase(direction)
				continue

			var other_id: int = int(room.neighbors[direction])

			if other_id < 0 or other_id >= plan.size():
				continue

			var other: GenRoom = plan[other_id]
			var other_direction: String = str(
				room.neighbor_doors.get(direction, "")
			)

			room.neighbors.erase(direction)
			room.neighbor_doors.erase(direction)
			room.loop_links.erase(direction)

			if other_direction != "":
				other.neighbors.erase(other_direction)
				other.neighbor_doors.erase(other_direction)
				other.loop_links.erase(other_direction)

# ------------------------------------------------------------
# Lookahead de fechamento: a porta consegue receber um terminal?
# ------------------------------------------------------------

func _has_boss_link_in_plan() -> bool:

	for room in plan:
		if (
			room.room_type == "terminal"
			and boss_link_templates.has(room.template)
		):
			return true

	return false

func _boss_link_direction(room: GenRoom) -> String:

	if room == null or room.room_type != "boss":
		return ""

	var free_dirs: Array[String] = _free_dirs(room)

	if free_dirs.is_empty():
		return ""

	# A primeira porta livre do BOSS recebe o boss-link.
	return free_dirs[0]

func _seal_templates_for_door(
	room: GenRoom,
	direction: String
	) -> Array[GenTemplate]:

	if (
		room != null
		and room.room_type == "boss"
		and not _has_boss_link_in_plan()
		and direction == _boss_link_direction(room)
	):
		return boss_link_templates

	return terminal_templates

func _can_seal(room: GenRoom, direction: String) -> bool:

	if room == null:
		return false

	if not room.template.door_pos.has(direction):
		return false

	# Testa cada terminal sem modificar o plano e sem consumir
	# aleatoriedade para ordenar candidatos.
	var seal_pool: Array[GenTemplate] = (
		_seal_templates_for_door(room, direction)
	)

	for template in seal_pool:

		for terminal_direction in template.door_dirs:

			var candidate: GenCandidate = _evaluate_placement(
				room,
				direction,
				template,
				terminal_direction,
				false,
				true
			)

			if candidate == null:
				continue

			# Usa a mesma regra geométrica do fechamento definitivo.
			# Impede que o caminho principal bloqueie uma saída
			# que precisará receber um terminal posteriormente.
			if _terminal_candidate_is_clear(
				room,
				candidate
			):
				return true

	return false

# Depois de colocar `room`: suas portas livres (se check_own) e as portas
# livres de salas vizinhas que ela possa ter bloqueado ainda podem ser
# fechadas por um terminal?
func _commit_keeps_sealable(
	room: GenRoom,
	check_own: bool
	) -> bool:

	if room == null:
		return false

	# Verifica as saídas da sala recém-criada quando solicitado.
	if check_own:

		for direction in _free_dirs(room):

			if not _can_seal(room, direction):

				_vlog(
					(
						"SALA REJEITADA: saída %s de %s "
						+ "não pode receber um terminal."
					) % [
						direction,
						_describe(room)
					]
				)

				return false

	# Verifica TODAS as portas ainda abertas nas salas existentes.
	# Isso impede que um corredor mais adiante bloqueie uma saída
	# que deveria continuar disponível para fechamento.
	for other in plan:

		if other.id == room.id:
			continue

		for direction in _free_dirs(other):

			if not _can_seal(other, direction):

				_vlog(
					(
						"SALA REJEITADA: %s bloquearia "
						+ "o fechamento de %s (%s)."
					) % [
						_describe(room),
						_describe(other),
						direction
					]
				)

				return false

	return true

# ============================================================
# PLANEJAMENTO: START
# ============================================================

func _plan_start() -> bool:

	_log("CRIANDO START")

	var options: Array[GenTemplate] = []

	for template in start_templates:
		options.append(template)

	if options.is_empty():
		return false

	_shuffle(options)

	var chosen: GenTemplate = options[0]

	var start_room: GenRoom = GenRoom.new()

	start_room.id = 0
	start_room.template = chosen
	start_room.room_type = "start"
	start_room.xform = Transform3D(Basis.IDENTITY, Vector3.ZERO)
	start_room.footprint = _transform_footprint(chosen.footprint, start_room.xform)
	start_room.bounds = _polygon_bounds(start_room.footprint)

	plan.append(start_room)

	_log("START: " + _describe(start_room))

	return true


# ============================================================
# PLANEJAMENTO: CAMINHO PRINCIPAL (DFS com backtracking)
# ============================================================

# Monta a sequência obrigatória do caminho principal.
# Para cada sala grande existe pelo menos um corredor pequeno antes dela.
# A sequência termina sempre em BOSS.
func _build_main_sequence() -> Array[String]:

	var total_large: int = main_room_count + 1

	# Pelo menos 1 corredor antes de cada sala grande.
	var corridors_per_gap: Array[int] = []

	for i in range(total_large):
		corridors_per_gap.append(1)

	var remaining: int = corridor_room_count - total_large

	while remaining > 0:

		var gap_index: int = rng.randi_range(0, total_large - 1)

		corridors_per_gap[gap_index] += 1

		remaining -= 1

	var sequence: Array[String] = []

	for large_index in range(total_large):

		for corridor_index in range(corridors_per_gap[large_index]):
			sequence.append("corridor")

		if large_index == total_large - 1:
			sequence.append("boss")
		else:
			sequence.append("main")

	return sequence

func _sequence_to_text(sequence: Array[String]) -> String:

	var parts: PackedStringArray = PackedStringArray()

	parts.append("START")

	for item in sequence:

		match item:
			"corridor":
				parts.append("P")
			"main":
				parts.append("MAIN")
			"boss":
				parts.append("BOSS")
			_:
				parts.append(item)

	return " -> ".join(parts)

func _plan_main_path() -> bool:

	var sequence: Array[String] = _build_main_sequence()

	_log("CRIANDO CAMINHO PRINCIPAL: " + _sequence_to_text(sequence))

	main_chain_ids.clear()
	main_chain_ids.append(0)

	search_steps = 0
	_deepest_step = 0

	var ok: bool = _extend_main_path(sequence, 0)

	if ok:

		_log("Caminho principal criado (%d salas, %d passos de busca)." % [
			sequence.size(),
			search_steps
		])

	else:

		var failed_type: String = ""

		if _deepest_step < sequence.size():
			failed_type = sequence[_deepest_step]

		_log("FALHA: caminho principal. Passo mais profundo: %d/%d (%s) | passos de busca: %d%s" % [
			_deepest_step + 1,
			sequence.size(),
			failed_type,
			search_steps,
			" (limite atingido)" if search_steps > MAX_MAIN_PATH_STEPS else ""
		])

	return ok


# DFS com backtracking que coloca uma sala por vez no caminho principal.
# Se uma escolha impedir as próximas salas, a sala é removida e outra
# rotação/template é tentada.
func _extend_main_path(sequence: Array[String], index: int) -> bool:	
	if index >= sequence.size():
		return true

	search_steps += 1

	if search_steps > MAX_MAIN_PATH_STEPS:
		return false

	if index > _deepest_step:
		_deepest_step = index

	var parent: GenRoom = plan[
		main_chain_ids[main_chain_ids.size() - 1]
	]


	var room_type: String = sequence[index]
	var is_last: bool = index == sequence.size() - 1

	var pool: Array[GenTemplate] = small_templates

	if room_type == "main":
		pool = large_templates

	elif room_type == "boss":
		pool = boss_templates


	var min_doors: int = 2

	if is_last and room_type != "boss":
		min_doors = 1

	_vlog(
		"  CRIANDO %s (passo %d/%d) a partir de %s"
		% [
			room_type,
			index + 1,
			sequence.size(),
			_describe(parent)
		]
	)

	var max_doors: int = 0

	if room_type == "corridor":
		max_doors = 2

	var candidates: Array[GenCandidate] = _collect_candidates(
		parent,
		pool,
		min_doors,
		max_doors,
		64,
	    ""
	)

	if candidates.is_empty():
		_vlog("  Nenhuma posição válida: voltando.")
		return false

	# ------------------------------------------------------------
	# Ordena os candidatos para favorecer curvas e agrupamento.
	# ------------------------------------------------------------

	var scored: Array = []

	for candidate in candidates:
		var score: float = _score_main_candidate(
			parent,
			candidate,
			index
		)

		scored.append({
			"candidate": candidate,
			"score": score
		})

	scored.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["score"]) > float(b["score"])
	)

	# Não escolhemos sempre o melhor.
	# Pegamos aleatoriamente entre os melhores.
	var selection_count: int = mini(6, scored.size())

	var selected_index: int = rng.randi_range(
		0,
		selection_count - 1
	)

	var selected: GenCandidate = scored[selected_index]["candidate"]

	# Primeiro tentamos o candidato escolhido.
	var ordered_candidates: Array[GenCandidate] = []
	ordered_candidates.append(selected)

	for entry in scored:
		var candidate: GenCandidate = entry["candidate"]

		if candidate == selected:
			continue

		ordered_candidates.append(candidate)

	for candidate in ordered_candidates:

		var room: GenRoom = _commit_candidate(
			parent,
			candidate,
			room_type
		)

		var check_own: bool = (
			is_last or
			_free_dirs(room).size() > 1
		)

		if _commit_keeps_sealable(room, check_own):

			main_chain_ids.append(room.id)

			if _extend_main_path(
				sequence,
				index + 1
			):
				return true

			main_chain_ids.remove_at(
				main_chain_ids.size() - 1
			)

		_uncommit_last(room)

	return false

func _score_main_candidate(
	parent: GenRoom,
	candidate: GenCandidate,
	index: int
	) -> float:

	var score: float = 0.0

	var candidate_center: Vector2 = Vector2(
		candidate.xform.origin.x,
		candidate.xform.origin.z
	)

	# ------------------------------------------------------------
	# 1. Evita ficar sempre andando na mesma direção.
	# ------------------------------------------------------------

	if main_chain_ids.size() >= 2:

		var previous: GenRoom = plan[
			main_chain_ids[main_chain_ids.size() - 2]
		]

		var previous_pos: Vector2 = Vector2(
			previous.xform.origin.x,
			previous.xform.origin.z
		)

		var parent_pos: Vector2 = Vector2(
			parent.xform.origin.x,
			parent.xform.origin.z
		)

		var old_direction: Vector2 = (
			parent_pos - previous_pos
		).normalized()

		var new_direction: Vector2 = (
			candidate_center - parent_pos
		).normalized()

		var alignment: float = old_direction.dot(new_direction)

		# Mesmo sentido = penalidade.
		if alignment > 0.9:
			score -= 60.0

		# Curva de 90 graus = bônus.
		elif absf(alignment) < 0.35:
			score += 40.0

		# Voltar para trás é ruim.
		elif alignment < -0.8:
			score -= 100.0

	# ------------------------------------------------------------
	# 2. Prefere manter o mapa relativamente agrupado.
	# ------------------------------------------------------------

	if plan.size() > 1:

		var center: Vector2 = Vector2.ZERO

		for room in plan:
			center += Vector2(
				room.xform.origin.x,
				room.xform.origin.z
			)

		center /= float(plan.size())

		var distance_to_center: float = (
			candidate_center.distance_to(center)
		)

		score -= distance_to_center * 0.015

	# ------------------------------------------------------------
	# 3. Favorece candidatos que possuem várias portas.
	# Isso gera mais oportunidades de ramificação.
	# ------------------------------------------------------------

	var free_doors: int = candidate.template.door_count() - 1

	score += float(free_doors) * 12.0

	# ------------------------------------------------------------
	# 4. Pequena aleatoriedade para impedir mapas idênticos.
	# ------------------------------------------------------------

	score += rng.randf_range(
		-20.0,
		20.0
	)

	return score

# ============================================================
# PLANEJAMENTO: RAMIFICAÇÕES
# ============================================================
func _count_branch_rooms_in_plan() -> int:

	var count: int = 0

	for room in plan:

		if room.room_type == "branch":
			count += 1

	return count

# Tenta adicionar as ramificações opcionais usando salas pequenas.
# Uma branch que não puder ser selada é descartada.
func _plan_branches() -> int:
	var required_branches: int = _required_branch_count()
	if required_branches <= 0:
		return 0

	_log(
	    "CRIANDO LABIRINTO DE BRANCHES (%d)"
		% required_branches
	)

	_branch_rooms_created = 0

	var sources: Array[GenRoom] = []

	# Reúne os pontos de partida possíveis do caminho principal.
	for room_id in main_chain_ids:

		if room_id < 0 or room_id >= plan.size():
			continue

		var room: GenRoom = plan[room_id]

		if room.room_type == "boss":
			continue

		if _free_dirs(room).is_empty():
			continue

		sources.append(room)

	_shuffle(sources)

	var created: int = 0

	# Repete a busca enquanto ainda for possível criar ramificações.
	while created < required_branches:

		if _branch_rooms_created >= max_branch_rooms_total:
			break

		var created_this_pass: bool = false

		# Alterna a ordem das salas entre as rodadas.
		_shuffle(sources)

		for source in sources:

			if created >= required_branches:
				break

			if _branch_rooms_created >= max_branch_rooms_total:
				break

			# Uma ramificação anterior pode ter ocupado uma porta.
			if _free_dirs(source).is_empty():
				continue

			if _create_branch_from(source, created + 1):

				created += 1
				created_this_pass = true

				_log(
					"PROGRESSO DAS BRANCHES: %d/%d | salas=%d"
					% [
						created,
						required_branches,
						_branch_rooms_created
					]
				)

		# Se nenhuma sala conseguiu iniciar uma nova ramificação,
		# não adianta repetir a mesma busca indefinidamente.
		if not created_this_pass:
			break

	_log(
		"LABIRINTO: %d/%d ramificações | %d salas de branch"
		% [
			created,
			required_branches,
			_branch_rooms_created
		]
	)

	return created

func _create_branch_from(
	source: GenRoom,
	branch_number: int
	) -> bool:

	if source == null:
		return false

	var free_dirs: Array[String] = (
		_ordered_branch_directions(source)
	)

	if free_dirs.is_empty():
		return false

	var min_length: int = mini(
		min_branch_length,
		max_branch_length
	)

	var max_length: int = maxi(
		min_branch_length,
		max_branch_length
	)

	for direction in free_dirs:

		# Mantém a primeira tentativa aleatória original.
		var preferred_length: int = rng.randi_range(
			min_length,
			max_length
		)

		var lengths_to_try: Array[int] = [
			preferred_length
		]

		# Prepara os demais comprimentos como alternativas.
		var alternatives: Array[int] = []

		for length in range(
			min_length,
			max_length + 1
		):

			if length != preferred_length:
				alternatives.append(length)

		_shuffle(alternatives)

		for length in alternatives:
			lengths_to_try.append(length)

		# Tenta cada comprimento antes de abandonar a direção.
		for branch_length in lengths_to_try:

			var initial_plan_size: int = plan.size()
			var initial_branch_rooms: int = (
				_branch_rooms_created
			)

			_vlog(
				"TENTANDO BRANCH %d | direção=%s | comprimento=%d"
				% [
					branch_number,
					direction,
					branch_length
				]
			)

			var success: bool = _grow_branch(
				source,
				direction,
				branch_length,
				0,
				true
			)

			if (
				success
				and _branch_rooms_created > initial_branch_rooms
			):

				_log(
					"BRANCH %d criada a partir de %s | direção=%s | comprimento=%d | salas=%d"
					% [
						branch_number,
						_describe(source),
						direction,
						branch_length,
						_branch_rooms_created - initial_branch_rooms
					]
				)

				return true

			# Desfaz completamente a tentativa malsucedida.
			while plan.size() > initial_plan_size:

				var last_room: GenRoom = plan[
					plan.size() - 1
				]

				_uncommit_last(last_room)

			# Restaura o contador antes da próxima tentativa.
			_branch_rooms_created = initial_branch_rooms

	return false

# ============================================================
# VALIDAÇÃO OBRIGATÓRIA DE RAMIFICAÇÕES
# ============================================================
func _polygon_intersection_area(
	poly_a: PackedVector2Array,
	poly_b: PackedVector2Array
	) -> float:

	if poly_a.size() < 3 or poly_b.size() < 3:
		return 0.0

	var intersections: Array[PackedVector2Array] = (
		Geometry2D.intersect_polygons(poly_a, poly_b)
	)

	var total_area: float = 0.0

	for polygon in intersections:

		if polygon.size() < 3:
			continue

		var twice_area: float = 0.0

		for i in range(polygon.size()):

			var p: Vector2 = polygon[i]
			var q: Vector2 = polygon[(i + 1) % polygon.size()]

			twice_area += p.x * q.y - q.x * p.y

		total_area += absf(twice_area) * 0.5

	return total_area

func _branch_candidate_is_clear(
	parent: GenRoom,
	candidate: GenCandidate,
	target_room: GenRoom = null,
	target_direction: String = ""
	) -> bool:

	if parent == null or candidate == null:
		return false

	if candidate.footprint.size() < 3:
		return false

	var target_exit: String = ""

	if target_room != null and target_direction != "":
		target_exit = _candidate_exit_to_target(
			candidate,
			target_room,
			target_direction
		)

	# Tolerância de encaixe da porta de entrada.
	var parent_allowed_depth: float = (
		collision_inset
		+ _template_overhang(
			parent.template,
			candidate.parent_dir
		)
		+ _template_overhang(
			candidate.template,
			candidate.new_dir
		)
	)

	for other in plan:

		if other.footprint.size() < 3:
			continue

		# ====================================================
		# SALA-PAI
		# ====================================================
		# Preserva a tolerância de encaixe da porta conectada.

		if other.id == parent.id:

			var parent_depth: float = _polygon_penetration(
				candidate.footprint,
				other.footprint
			)

			if parent_depth > parent_allowed_depth:
				return false

			continue

		# ====================================================
		# DESTINO DE LOOP
		# ====================================================
		# A tolerância extra só é permitida se houver uma
		# porta de saída alinhada para completar a ligação.

		if (
			target_room != null
			and other.id == target_room.id
			and target_exit != ""
		):

			var target_allowed_depth: float = (
				collision_inset
				+ _template_overhang(
					candidate.template,
					target_exit
				)
				+ _template_overhang(
					other.template,
					target_direction
				)
			)

			var target_depth: float = _polygon_penetration(
				candidate.footprint,
				other.footprint
			)

			if target_depth > target_allowed_depth:
				return false

			continue

		# ====================================================
		# TODAS AS OUTRAS SALAS
		# ====================================================
		# Verifica a interseção geométrica diretamente.
		# Não depende do SAT nem do retângulo delimitador.
		# Abrange caminho principal e branches já colocadas.

		var intersection_area: float = _polygon_intersection_area(
			candidate.footprint,
			other.footprint
		)

		if intersection_area > 0.001:

			_vlog(
				"RAMIFICAÇÃO REJEITADA: %s invadiria %s | área=%.4f"
				% [
					str(candidate.template.path.get_file()),
					_describe(other),
					intersection_area
				]
			)

			return false

	return true

func _candidate_exit_to_target(
	candidate: GenCandidate,
	target_room: GenRoom,
	target_direction: String
	) -> String:

	if candidate == null or target_room == null:
		return ""

	var target_pos: Vector3 = _door_world_pos(
		target_room,
		target_direction
	)

	var target_normal: Vector3 = _door_world_dir(
		target_room,
		target_direction
	)

	for exit_direction in candidate.template.door_dirs:

		if exit_direction == candidate.new_dir:
			continue

		var local_pos: Vector3 = candidate.template.door_pos[
			exit_direction
		]

		var exit_pos: Vector3 = candidate.xform * local_pos

		var exit_normal: Vector3 = (
			candidate.xform.basis
			* DIRECTION_VECTORS[exit_direction]
		).normalized()

		var gap: float = Vector2(
			exit_pos.x - target_pos.x,
			exit_pos.z - target_pos.z
		).length()

		if gap > loop_connection_tolerance:
			continue

		if exit_normal.dot(target_normal) > -0.85:
			continue

		return exit_direction

	return ""

func _try_place_upgrade_at_branch_tip(
		branch_room: GenRoom
		) -> bool:

		if branch_room == null:
			return false

		if upgrade_templates.is_empty():
			return false

		# Procura posições válidas para uma sala de upgrade
		# que tenha exatamente uma porta.
		var candidates: Array[GenCandidate] = _collect_candidates(
			branch_room,
			upgrade_templates,
			1,
			1,
			BRANCH_CANDIDATES_PER_STEP,
			""
		)

		_shuffle(candidates)

		for candidate in candidates:

			# Impede que o upgrade invada outra sala.
			if not _terminal_candidate_is_clear(
				branch_room,
				candidate
			):
				continue

			# Conecta o upgrade à ponta da ramificação.
			var upgrade_room: GenRoom = _commit_candidate(
				branch_room,
				candidate,
				"upgrade"
			)

			# Confere se as outras portas abertas do mapa
			# ainda poderão ser fechadas corretamente.
			if _commit_keeps_sealable(upgrade_room, true):

				_log(
				    "UPGRADE ADICIONADO NA PONTA: %s"
					% _describe(upgrade_room)
				)

			return true
			# Se o posicionamento prejudicar o mapa,
			# desfaz somente essa tentativa.
			_uncommit_last(upgrade_room)

		return false

func _grow_branch(
	parent: GenRoom,
	parent_dir: String,
	remaining_length: int,
	depth: int,
	is_main_branch: bool
	) -> bool:

	# Recalcula o contador para evitar valores negativos.
	_branch_rooms_created = _count_branch_rooms_in_plan()

	if remaining_length <= 0:
		return false

	if depth > max_branch_depth:
		return false

	if _branch_rooms_created >= max_branch_rooms_total:
		return false

	# ========================================================
	# CANDIDATOS DE RAMIFICAÇÃO
	# ========================================================

	var candidates: Array[GenCandidate] = _collect_candidates(
		parent,
		small_templates,
		2,
		2,
		BRANCH_CANDIDATES_PER_STEP,
		parent_dir
	)

	if candidates.is_empty():
		return false

	_shuffle(candidates)

	for candidate in candidates:

		_branch_rooms_created = _count_branch_rooms_in_plan()

		if _branch_rooms_created >= max_branch_rooms_total:
			return false

		# Não permite invadir salas existentes.
		if not _branch_candidate_is_clear(parent, candidate):
			continue

		# ====================================================
		# ADICIONAR SALA
		# ====================================================

		var branch_room: GenRoom = _commit_candidate(
			parent,
			candidate,
			"branch"
		)

		_branch_rooms_created = _count_branch_rooms_in_plan()

		# Verifica se a nova sala bloqueia portas de outras
		# salas que ainda precisam receber terminais.
		if not _commit_keeps_sealable(branch_room, false):

			_uncommit_last(branch_room)

			_branch_rooms_created = _count_branch_rooms_in_plan()

			continue

		# ====================================================
		# FIM DA RAMIFICAÇÃO
		# ====================================================

		if remaining_length <= 1:

			var side_branch_created: bool = false

			# Tenta continuar o labirinto com uma ramificação
			# secundária, quando permitido.
			if (
				depth < max_branch_depth
				and rng.randi_range(0, 99) < side_branch_chance
			):

				side_branch_created = _try_side_branch_limited(
					branch_room,
					depth + 1
				)

			if side_branch_created:

				_branch_rooms_created = _count_branch_rooms_in_plan()

				return true

			# Se ainda faltam upgrades obrigatórios,
			# esta ponta precisa receber uma sala de upgrade.
			if _count_plan_type("upgrade") < upgrade_room_count:

				if _try_place_upgrade_at_branch_tip(branch_room):

					_branch_rooms_created = _count_branch_rooms_in_plan()

					return true

				# Não foi possível colocar o upgrade.
				# Desfaz esta ponta e tenta outra alternativa.
				_uncommit_last(branch_room)

				_branch_rooms_created = _count_branch_rooms_in_plan()

				continue


			# A ramificação só pode terminar se todas as portas
			# que sobraram puderem ser fechadas com terminais.
			var endpoint_sealable: bool = true

			for exit_direction in _free_dirs(branch_room):

				if not _can_seal(
					branch_room,
					exit_direction
				):

					endpoint_sealable = false
					break

			if endpoint_sealable:

				_branch_rooms_created = _count_branch_rooms_in_plan()

				return true

			# A ponta não pode ser fechada. Desfaz essa sala
			# e tenta outra alternativa.
			_uncommit_last(branch_room)

			_branch_rooms_created = _count_branch_rooms_in_plan()

			continue

		# ====================================================
		# CONTINUAR A RAMIFICAÇÃO
		# ====================================================

		var free_dirs: Array[String] = _ordered_branch_directions(
			branch_room
		)

		if free_dirs.is_empty():

			_uncommit_last(branch_room)

			_branch_rooms_created = _count_branch_rooms_in_plan()

			continue

		for next_dir in free_dirs:

			var before_size: int = plan.size()

			if _grow_branch(
				branch_room,
				next_dir,
				remaining_length - 1,
				depth,
				false
			):

				_branch_rooms_created = _count_branch_rooms_in_plan()

				return true

			# -----------------------------------------------
			# BACKTRACK DA CONTINUAÇÃO
			# -----------------------------------------------

			while plan.size() > before_size:

				var rollback_room: GenRoom = plan[
					plan.size() - 1
				]

				_uncommit_last(rollback_room)

			_branch_rooms_created = _count_branch_rooms_in_plan()

		# Nenhuma continuação funcionou. Desfaz a sala atual.
		if (
			not plan.is_empty()
			and plan[plan.size() - 1] == branch_room
		):

			_uncommit_last(branch_room)

		_branch_rooms_created = _count_branch_rooms_in_plan()

	return false

func _try_side_branch_limited(
	source: GenRoom,
	depth: int
	) -> bool:

	_branch_rooms_created = _count_branch_rooms_in_plan()

	if depth > max_branch_depth:
		return false

	if _branch_rooms_created >= max_branch_rooms_total:
		return false

	var dirs: Array[String] = _ordered_branch_directions(source)

	if dirs.is_empty():
		return false

	for direction in dirs:

		_branch_rooms_created = _count_branch_rooms_in_plan()

		var remaining_budget: int = (
			max_branch_rooms_total
			- _branch_rooms_created
		)

		if remaining_budget <= 0:
			return false

		var length: int = rng.randi_range(
			min_branch_length,
			max_branch_length
		)

		length = mini(length, remaining_budget)

		var initial_size: int = plan.size()

		if _grow_branch(
			source,
			direction,
			length,
			depth,
			false
		):

			_branch_rooms_created = _count_branch_rooms_in_plan()

			return true

		# Desfaz completamente qualquer tentativa incompleta.
		while plan.size() > initial_size:

			var rollback_room: GenRoom = plan[
				plan.size() - 1
			]

			_uncommit_last(rollback_room)

		_branch_rooms_created = _count_branch_rooms_in_plan()

	return false

func _create_one_branch(branch_number: int) -> bool:

	var sources: Array[GenRoom] = []

	for room in plan:

		if room.room_type == "boss" or room.room_type == "terminal":
			continue

		if _free_dirs(room).is_empty():
			continue

		sources.append(room)

	_shuffle(sources)

	for source in sources:

		var candidates: Array[GenCandidate] = _collect_candidates(
			source,
			small_templates,
			2,
			0,
			CANDIDATES_PER_STEP,
			""
		)

		for candidate in candidates:

			var branch: GenRoom = _commit_candidate(source, candidate, "branch")

			if _commit_keeps_sealable(branch, true):

				_log("BRANCH %d: %s <- %s (%s -> %s)" % [
					branch_number,
					_describe(branch),
					_describe(source),
					candidate.parent_dir,
					candidate.new_dir
				])

				return true

			_uncommit_last(branch)

	return false


# ============================================================
# PLANEJAMENTO: LOOPS
# ============================================================

# Procura portas livres próximas e voltadas uma para a outra para criar
# conexões extras. Loops grandes->grandes são proibidos pela regra de
# espaçamento do mapa.
func _plan_loops() -> int:
	if loop_count <= 0:
		return 0

	_log("CRIANDO LOOPS REAIS (%d)" % loop_count)

	var created: int = 0

	while created < loop_count:

		var loop_created: bool = _create_real_loop(created + 1)

		if not loop_created:
			_log(
				"Não foi possível criar mais loops. "
				+ "Criados: %d/%d"
				% [created, loop_count]
			)
			break

		created += 1

	return created

func _create_real_loop(loop_number: int) -> bool:
	var doors: Array = _collect_loop_doors()

	if doors.size() < 2:
		return false

	_shuffle(doors)

	for i in range(doors.size()):

		var a: Dictionary = doors[i]

		for j in range(i + 1, doors.size()):

			var b: Dictionary = doors[j]

			var room_a: GenRoom = a["room"]
			var room_b: GenRoom = b["room"]

			if room_a.id == room_b.id:
				continue

			if _are_linked(room_a.id, room_b.id):
				continue

			var pos_a: Vector2 = a["position"]
			var pos_b: Vector2 = b["position"]

			var distance: float = pos_a.distance_to(pos_b)

			if distance > loop_search_distance:
				continue

			# As portas precisam estar aproximadamente
			# apontadas uma para a outra.
			var normal_a: Vector2 = a["normal"]
			var normal_b: Vector2 = b["normal"]

			if normal_a.dot(normal_b) > -0.75:
				continue

			if _try_build_loop_bridge(
				room_a,
				str(a["direction"]),
				room_b,
				str(b["direction"]),
				loop_number
			):
				return true

	return false

func _collect_loop_doors() -> Array:
	var result: Array = []

	for room in plan:

		if room.room_type == "terminal":
			continue

		if room.room_type == "boss":
			continue

		if room.room_type == "start":
			continue

		for direction in _free_dirs(room):

			var position_3d: Vector3 = _door_world_pos(
				room,
				direction
			)

			var normal_3d: Vector3 = _door_world_dir(
				room,
				direction
			)

			result.append({
				"room": room,
				"direction": direction,
				"position": Vector2(
					position_3d.x,
					position_3d.z
				),
				"normal": Vector2(
					normal_3d.x,
					normal_3d.z
				)
			})

	return result

func _try_build_loop_bridge(
	room_a: GenRoom,
	dir_a: String,
	room_b: GenRoom,
	dir_b: String,
	loop_number: int
	) -> bool:

	var initial_size: int = plan.size()

	# Primeiro, tenta conectar as duas salas diretamente.
	if _try_direct_loop_connection(
		room_a,
		dir_a,
		room_b,
		dir_b
	):
		_log(
			"LOOP %d: ligação direta %s <-> %s"
			% [
				loop_number,
				_describe(room_a),
				_describe(room_b)
			]
		)
		return true

	# Se não houver conexão direta, procura um caminho formado
	# por salas pequenas, permitindo voltar atrás quando necessário.
	if _grow_loop_bridge_path(
		room_a,
		room_b,
		dir_b,
		max_loop_bridge_rooms
	):
		_log(
			"LOOP %d criado com ponte de %d sala(s)"
			% [
				loop_number,
				plan.size() - initial_size
			]
		)
		return true

	# Falhou: remove somente as salas adicionadas nesta tentativa.
	while plan.size() > initial_size:
		_uncommit_last(plan[plan.size() - 1])

	return false


	# ------------------------------------------------------------
	# Primeiro tentamos uma ligação direta.
	# ------------------------------------------------------------

	if _try_direct_loop_connection(
		room_a,
		dir_a,
		room_b,
		dir_b
	):
		_log(
			"LOOP %d: ligação direta %s <-> %s"
			% [
				loop_number,
				_describe(room_a),
				_describe(room_b)
			]
		)

		return true

	# ------------------------------------------------------------
	# Se não der, criamos uma pequena ponte de corredores.
	# ------------------------------------------------------------

	var bridge_length: int = rng.randi_range(
		1,
		max_loop_bridge_rooms
	)

	var current_room: GenRoom = room_a
	var current_direction: String = dir_a

	for step in range(bridge_length):

		var candidates: Array[GenCandidate] = _collect_candidates(
			current_room,
			small_templates,
			2,
			0,
			CANDIDATES_PER_STEP,
			current_direction
		)

		if candidates.is_empty():
			while plan.size() > initial_size:
				_uncommit_last(plan[plan.size() - 1])

			return false

		_shuffle(candidates)

		var connected: bool = false

		for candidate in candidates:

			var bridge_room: GenRoom = _commit_candidate(
				current_room,
				candidate,
				"branch"
			)

			if not _commit_keeps_sealable(
				bridge_room,
				false
			):
				_uncommit_last(bridge_room)
				continue

			current_room = bridge_room

			# Procuramos uma porta que possa apontar para B.
			var target_direction: String = _find_best_bridge_exit(
				current_room,
				room_b
			)

			if target_direction != "":
				if _try_connect_existing_room(
					current_room,
					target_direction,
					room_b,
					dir_b
				):
					_log(
						"LOOP %d criado com ponte de %d sala(s)"
						% [
							loop_number,
							plan.size() - initial_size
						]
					)

					return true

			connected = true
			break

		if not connected:
			while plan.size() > initial_size:
				_uncommit_last(plan[plan.size() - 1])

			return false

	# Não conseguiu fechar o loop.
	while plan.size() > initial_size:
		_uncommit_last(plan[plan.size() - 1])

	return false

func _grow_loop_bridge_path(
	current_room: GenRoom,
	target_room: GenRoom,
	target_direction: String,
	remaining_rooms: int
	) -> bool:

	if remaining_rooms <= 0:
		return false

	var parent_directions: Array[String] = _free_dirs(current_room)
	_shuffle(parent_directions)

	# Experimenta todas as saídas livres da sala atual.
	for parent_direction in parent_directions:

		var candidates: Array[GenCandidate] = _collect_candidates(
			current_room,
			small_templates,
			2,
			2,
			CANDIDATES_PER_STEP,
			parent_direction
		)

		_shuffle(candidates)

		for candidate in candidates:

			var size_before: int = plan.size()

			var bridge_room: GenRoom = _commit_candidate(
				current_room,
				candidate,
				"branch"
			)

			if not _commit_keeps_sealable(
				bridge_room,
				false
			):
				_uncommit_last(bridge_room)
				continue

			# Primeiro tenta fechar o loop diretamente a partir
			# de cada porta livre da sala intermediária.
			var exit_directions: Array[String] = _free_dirs(bridge_room)
			_shuffle(exit_directions)

			for exit_direction in exit_directions:
				if _try_connect_existing_room(
					bridge_room,
					exit_direction,
					target_room,
					target_direction
				):
					return true

			# Se não fechou, tenta estender a ponte usando
			# mais salas pequenas.
			if remaining_rooms > 1:
				if _grow_loop_bridge_path(
					bridge_room,
					target_room,
					target_direction,
					remaining_rooms - 1
				):
					return true

			# Backtracking: desfaz esta sala e qualquer sala
			# que ainda tenha sido adicionada depois dela.
			while plan.size() > size_before:
				_uncommit_last(plan[plan.size() - 1])

	return false

# ============================================================
# AJUSTES DE ALINHAMENTO NAS CONEXÕES DE LOOPS E BRANCHES
# ============================================================

func _try_direct_loop_connection(
	room_a: GenRoom,
	dir_a: String,
	room_b: GenRoom,
	dir_b: String
	) -> bool:

	if not _free_dirs(room_a).has(dir_a):
		return false

	if not _free_dirs(room_b).has(dir_b):
		return false

	var pos_a: Vector3 = _door_world_pos(room_a, dir_a)
	var pos_b: Vector3 = _door_world_pos(room_b, dir_b)

	var distance: float = Vector2(
		pos_a.x - pos_b.x,
		pos_a.z - pos_b.z
	).length()

	if distance > loop_connection_tolerance:
		return false

	var normal_a: Vector3 = _door_world_dir(room_a, dir_a)
	var normal_b: Vector3 = _door_world_dir(room_b, dir_b)

	if normal_a.dot(normal_b) > -0.85:
		return false

	# Validação rígida: impede que salas de loops diretos colidam em áreas indesejadas
	if prevent_room_overlap:
		var connection_allowance: float = _template_overhang(room_a.template, dir_a) + _template_overhang(room_b.template, dir_b)
		var depth: float = _polygon_penetration(room_a.footprint, room_b.footprint)
		var max_allowed: float = collision_inset + connection_allowance
		if depth > max_allowed:
			return false

	_link_rooms(
		room_a,
		dir_a,
		room_b,
		dir_b,
		true
	)

	return true

func _try_connect_existing_room(
	bridge_room: GenRoom,
	bridge_direction: String,
	target_room: GenRoom,
	target_direction: String
	) -> bool:

	if not _free_dirs(bridge_room).has(bridge_direction):
		return false

	if not _free_dirs(target_room).has(target_direction):
		return false

	var bridge_position: Vector3 = _door_world_pos(
		bridge_room,
		bridge_direction
	)

	var target_position: Vector3 = _door_world_pos(
		target_room,
		target_direction
	)

	var distance: float = Vector2(
		bridge_position.x - target_position.x,
		bridge_position.z - target_position.z
	).length()

	if distance > loop_connection_tolerance:
		return false

	var bridge_normal: Vector3 = _door_world_dir(
		bridge_room,
		bridge_direction
	)

	var target_normal: Vector3 = _door_world_dir(
		target_room,
		target_direction
	)

	if bridge_normal.dot(target_normal) > -0.85:
		return false

	# CORREÇÃO: Passamos bridge_room.id como parent_id para a sala ignorar a si mesma 
	# na verificação de overlap, evitando o falso positivo de auto-colisão.
	if prevent_room_overlap:
		var link_allowance: float = _template_overhang(bridge_room.template, bridge_direction) + _template_overhang(target_room.template, target_direction)
		var extra_allowances: Dictionary = {
			target_room.id: collision_inset + link_allowance
		}
		
		var overlap_id: int = _find_overlap(
			bridge_room.footprint,
			false,
			bridge_room.id,
			collision_inset,
			extra_allowances
		)
		
		if overlap_id >= 0:
			return false

	_link_rooms(
		bridge_room,
		bridge_direction,
		target_room,
		target_direction,
		true
	)

	return true

func _find_loop_pair() -> Array:

	var ids: Array[int] = []
	var dirs: Array[String] = []
	var positions: Array[Vector2] = []
	var normals: Array[Vector2] = []

	for room in plan:

		if (
			room.room_type == "boss"
			or room.room_type == "start"
			or room.room_type == "terminal"
		):
			continue

		for direction in _free_dirs(room):

			var door_world: Vector3 = _door_world_pos(room, direction)
			var door_normal: Vector3 = _door_world_dir(room, direction)

			ids.append(room.id)
			dirs.append(direction)
			positions.append(Vector2(door_world.x, door_world.z))
			normals.append(Vector2(door_normal.x, door_normal.z))

	var options: Array = []

	for i in range(ids.size()):

		for j in range(i + 1, ids.size()):

			if ids[i] == ids[j]:
				continue

			var loop_room_a: GenRoom = plan[ids[i]]
			var loop_room_b: GenRoom = plan[ids[j]]

			if loop_room_a.template.is_large and loop_room_b.template.is_large:
				continue

			if _are_linked(ids[i], ids[j]):
				continue

			if positions[i].distance_to(positions[j]) > loop_connection_tolerance:
				continue

			if normals[i].dot(normals[j]) > -0.85:
				continue

			options.append([ids[i], dirs[i], ids[j], dirs[j]])

	if options.is_empty():
		return []

	_shuffle(options)
	return options[0] as Array

func _find_best_bridge_exit(
	bridge_room: GenRoom,
	target_room: GenRoom
	) -> String:

	var target_position: Vector2 = Vector2(
		target_room.xform.origin.x,
		target_room.xform.origin.z
	)

	var best_direction: String = ""
	var best_distance: float = INF

	for direction in _free_dirs(bridge_room):

		var door_position: Vector3 = _door_world_pos(
			bridge_room,
			direction
		)

		var distance: float = Vector2(
			door_position.x,
			door_position.z
		).distance_to(target_position)

		if distance < best_distance:
			best_distance = distance
			best_direction = direction

	return best_direction


# ============================================================
# PLANEJAMENTO: FECHAR TODAS AS PORTAS (DFS com backtracking)
# ============================================================

# Fecha todas as portas que sobraram usando salas de 1 porta.
# Também usa backtracking, porque um terminal pode bloquear outro.
func _terminal_candidate_is_clear(
	parent: GenRoom,
	candidate: GenCandidate,
	track: bool = false
	) -> bool:

	if parent == null or candidate == null:
		return false

	if candidate.footprint.size() < 3:
		return false

	var candidate_bounds: Rect2 = _polygon_bounds(
		candidate.footprint
	)

	var broad_margin: float = maxf(collision_inset, 0.05)

	for other in plan:

		# A colisão com a sala-pai já foi verificada
		# durante _evaluate_placement().
		if other.id == parent.id:
			continue

		if other.footprint.size() < 3:
			continue

		# Evita calcular interseções quando as áreas estão distantes.
		if not candidate_bounds.grow(broad_margin).intersects(
			other.bounds
		):
			continue

		var overlap_area: float = _polygon_intersection_area(
			candidate.footprint,
			other.footprint
		)

		# Só tolera pequenas interseções numéricas nas quinas.
		# Sobreposições grandes continuam proibidas.
		if overlap_area > TERMINAL_OVERLAP_AREA_TOLERANCE:

			var message: String = (
				"TERMINAL REJEITADO: %s com %s | área=%.4f"
				% [
					candidate.template.path.get_file(),
					_describe(other),
					overlap_area
				]
			)

			if track:
				_log(message)
			else:
				_vlog(message)

			return false

	return true

func _plan_seal() -> bool:

	var door_room_ids: Array[int] = []
	var door_dirs: Array[String] = []

	for room in plan:

		for direction in _free_dirs(room):

			door_room_ids.append(room.id)
			door_dirs.append(direction)

	_log("FECHANDO PORTAS: %d porta(s) aberta(s)" % door_room_ids.size())

	search_steps = 0

	if not _seal_step(door_room_ids, door_dirs, 0):

		_log("FALHA: não foi possível fechar todas as portas (passos: %d%s)." % [
			search_steps,
			" - limite atingido" if search_steps > MAX_SEAL_STEPS else ""
		])

		return false

	if _plan_free_door_count() != 0:

		_log("FALHA: ainda existem portas abertas após o fechamento.")
		return false

	_log("Todas as portas foram fechadas.")

	return true

func _seal_step(
	room_ids_to_seal: Array[int],
	dirs_to_seal: Array[String],
	index: int
	) -> bool:

	if index >= room_ids_to_seal.size():
		return true

	search_steps += 1

	if search_steps > MAX_SEAL_STEPS:
		_log("FECHAMENTO: limite de busca atingido.")
		return false

	var parent_id: int = room_ids_to_seal[index]

	if parent_id < 0 or parent_id >= plan.size():
		_log("FECHAMENTO: ID de sala inválido: %d" % parent_id)
		return false

	var parent: GenRoom = plan[parent_id]
	var direction: String = dirs_to_seal[index]

	if parent.neighbors.has(direction):
		return _seal_step(
			room_ids_to_seal,
			dirs_to_seal,
			index + 1
		)

	_log(
		"FECHAMENTO [%d]: sala #%d (%s), porta %s"
		% [
			index + 1,
			parent.id,
			parent.template.path.get_file(),
			direction
		]
	)
	var seal_pool: Array[GenTemplate] = (
		_seal_templates_for_door(parent, direction)
	)

	var candidates: Array[GenCandidate] = _collect_candidates(
		parent,
		seal_pool,
		1,
		1,
		99,
		direction,
		true
	)

	_log(
		"  Terminais candidatos encontrados: %d"
		% candidates.size()
	)

	if candidates.is_empty():
		_log(
			"  FALHA: nenhum terminal passou pela avaliação "
			+ "de posicionamento para esta porta."
		)
		return false

	for candidate in candidates:

		if not _terminal_candidate_is_clear(parent, candidate, true):
			_log(
				"  TERMINAL BLOQUEADO: %s"
				% candidate.template.path.get_file()
			)
			continue

		var terminal: GenRoom = _commit_candidate(
			parent,
			candidate,
			"terminal"
		)

		if boss_link_templates.has(candidate.template):
			_log(
				"  BOSS-LINK ADICIONADO: %s"
				% candidate.template.path.get_file()
			)
		else:
			_log(
				"  TERMINAL ADICIONADO: %s"
				% candidate.template.path.get_file()
			)

		if _seal_step(
			room_ids_to_seal,
			dirs_to_seal,
			index + 1
		):
			return true

		_log("  RETROCESSO: removendo terminal e testando outra opção.")
		_uncommit_last(terminal)

	_log(
		"  FALHA FINAL: nenhuma opção fechou a porta %s da sala #%d."
		% [direction, parent.id]
	)

	return false

# ============================================================
# VALIDAÇÃO DO PLANO
# ============================================================

func _count_plan_type(room_type: String) -> int:

	var count: int = 0

	for room in plan:

		if room.room_type == room_type:
			count += 1

	return count


# Validação final da regra "uma sala pequena entre salas grandes".
#
# Esta segunda verificação é proposital: mesmo que uma sala tenha passado
# pelo filtro no momento em que foi criada, o mapa ainda pode receber loops,
# branches e terminais depois. Assim garantimos que a regra continue válida
# no plano completo.
func _validate_large_room_spacing() -> bool:

	if (
		not enforce_large_room_spacing
		and not enforce_large_small_spacing
	):
		return true

	for i in range(plan.size()):

		for j in range(i + 1, plan.size()):

			var room_a: GenRoom = plan[i]
			var room_b: GenRoom = plan[j]

			# ------------------------------------------------
			# SALAS CONECTADAS
			# ------------------------------------------------
			#
			# Essas salas precisam estar fisicamente encostadas
			# pela porta. Portanto não aplicamos o gap.
			#

			if _are_linked(
				room_a.id,
				room_b.id
			):
				continue

			var required_gap: float = (
				_required_spacing_between(
					room_a,
					room_b
				)
			)

			if required_gap <= 0.0:
				continue

			var actual_gap: float = _bounds_gap(
				room_a.bounds,
				room_b.bounds
			)

			if actual_gap + 0.001 < required_gap:

				var relation: String = (
					"PEQUENA <-> PEQUENA"
				)

				if (
					room_a.template.is_large
					and room_b.template.is_large
				):

					relation = "GRANDE <-> GRANDE"

				elif (
					room_a.template.is_large
					or room_b.template.is_large
				):

					relation = "GRANDE <-> PEQUENA"

				return _reject(
					"espaçamento insuficiente ("
					+ relation
					+ "): "
					+ _describe(room_a)
					+ " <-> "
					+ _describe(room_b)
					+ " | gap="
					+ str(snappedf(
						actual_gap,
						0.001
					))
					+ " | mínimo="
					+ str(snappedf(
						required_gap,
						0.001
					))
				)

	return true

# Faz a validação completa do plano matemático antes de instanciar cenas:
# contagens, portas, espaçamento, overlap e conectividade.
func _validate_plan() -> bool:

	_log("VALIDANDO MAPA")

	if plan.is_empty():
		return _reject("plano vazio")

	# ========================================================
	# TRAVA ANTI-DUPLICAÇÃO
	# ========================================================

	for i in range(plan.size()):

		var r_a: GenRoom = plan[i]

		for j in range(i + 1, plan.size()):

			var r_b: GenRoom = plan[j]

			if r_a.xform.origin.distance_to(
				r_b.xform.origin
			) < 1.0:

				return _reject(
					"salas duplicadas ou sobrepostas na mesma região: "
					+ _describe(r_a)
					+ " e "
					+ _describe(r_b)
				)

	# ========================================================
	# CONTAGENS
	# ========================================================

	var starts: int = _count_plan_type("start")

	if starts != 1:
		return _reject(
			"quantidade de START = " + str(starts)
		)

	var bosses: int = _count_plan_type("boss")

	if bosses != 1:
		return _reject(
			"quantidade de BOSS = " + str(bosses)
		)
		
	
	# ========================================================
	# VALIDAR QUANTIDADE OBRIGATÓRIA DE UPGRADES
	# ========================================================

	var upgrades: int = _count_plan_type("upgrade")

	if upgrades != upgrade_room_count:

		return _reject(
	        "salas de UPGRADE = "
			+ str(upgrades)
			+ " (esperado "
			+ str(upgrade_room_count)
			+ ")"
		)

	# Cada upgrade precisa ser uma ponta de ramificação.
	for upgrade in plan:

		if upgrade.room_type != "upgrade":
			continue

		if (
			upgrade.template.door_count() != 1
			or upgrade.neighbors.size() != 1
		):
			return _reject(
	            "sala de upgrade sem exatamente uma ligação: "
				+ _describe(upgrade)
			)

		var attached_to_branch: bool = false

		for neighbor_value in upgrade.neighbors.values():

			var neighbor_id: int = int(neighbor_value)

			if neighbor_id < 0 or neighbor_id >= plan.size():
				continue

			if plan[neighbor_id].room_type == "branch":
				attached_to_branch = true

		if not attached_to_branch:

			return _reject(
	            "sala de upgrade não está conectada a uma ramificação: "
				+ _describe(upgrade)
			)
	
	
	
	
	# ========================================================
	# VALIDAR A LIGAÇÃO ESPECIAL DO BOSS
	# ========================================================

	var boss_link_count: int = 0

	for room in plan:

		if room.room_type != "terminal":
			continue

		if not boss_link_templates.has(room.template):
			continue

		boss_link_count += 1

		var connected_to_boss: bool = false

		for neighbor_key in room.neighbors.keys():

			var neighbor_id: int = int(
				room.neighbors[neighbor_key]
			)

			if (
				neighbor_id >= 0
				and neighbor_id < plan.size()
				and plan[neighbor_id].room_type == "boss"
			):
				connected_to_boss = true
				break

		if not connected_to_boss:
			return _reject(
				"sala boss-link não está conectada diretamente ao BOSS"
			)

	if boss_link_count != 1:
		return _reject(
			"quantidade de salas BOSS-LINK = "
			+ str(boss_link_count)
			+ " (esperado 1)"
		)

	var mains: int = _count_plan_type("main")

	if mains != main_room_count:
		return _reject(
			"salas MAIN = " + str(mains)
			+ " (esperado " + str(main_room_count) + ")"
		)

	var corridors: int = _count_plan_type("corridor")

	if corridors != corridor_room_count:
		return _reject(
			"corredores = " + str(corridors)
			+ " (esperado " + str(corridor_room_count) + ")"
		)

	# ========================================================
	# VALIDAR SALAS, PORTAS E LIGAÇÕES
	# ========================================================

	for room in plan:

		if not room.template.valid:
			return _reject(
				"template inválido em " + _describe(room)
			)

		if not room.xform.is_finite():
			return _reject(
				"transformação inválida em " + _describe(room)
			)

		var free_here: Array[String] = _free_dirs(room)

		if not free_here.is_empty():
			return _reject(
				"porta aberta em "
				+ _describe(room)
				+ " ("
				+ free_here[0]
				+ ")"
			)

		if (room.room_type == "terminal" or room.room_type == "upgrade"):

			if (
				room.template.door_count() != 1
				or room.neighbors.size() != 1
			):
				return _reject(
					"terminal sem exatamente 1 porta: "
					+ _describe(room)
				)

		for key in room.neighbors.keys():

			var dir_a: String = str(key)
			var other_id: int = int(room.neighbors[key])

			if other_id < 0 or other_id >= plan.size():
				return _reject(
					"vizinho inexistente em "
					+ _describe(room)
				)

			var other: GenRoom = plan[other_id]

			if not room.neighbor_doors.has(key):
				return _reject(
					"porta do vizinho não definida em "
					+ _describe(room)
				)

			var dir_b: String = str(
				room.neighbor_doors[key]
			)

			if (
				not other.neighbors.has(dir_b)
				or int(other.neighbors[dir_b]) != room.id
			):
				return _reject(
					"ligação assimétrica entre "
					+ _describe(room)
					+ " e "
					+ _describe(other)
				)

			# -----------------------------------------------
			# ALINHAMENTO DAS PORTAS
			# -----------------------------------------------

			var pos_a: Vector3 = _door_world_pos(
				room,
				dir_a
			)

			var pos_b: Vector3 = _door_world_pos(
				other,
				dir_b
			)

			var gap: float = Vector2(
				pos_a.x - pos_b.x,
				pos_a.z - pos_b.z
			).length()

			var allowed: float = DOOR_ALIGNMENT_EPSILON

			if room.loop_links.has(key):
				allowed = (
					loop_connection_tolerance
					+ DOOR_ALIGNMENT_EPSILON
				)

			if gap > allowed:
				return _reject(
					"portas desalinhadas ("
					+ str(snappedf(gap, 0.001))
					+ ") entre "
					+ _describe(room)
					+ " e "
					+ _describe(other)
				)

			# -----------------------------------------------
			# ORIENTAÇÃO DAS PORTAS
			# -----------------------------------------------

			var normal_a: Vector3 = _door_world_dir(
				room,
				dir_a
			)

			var normal_b: Vector3 = _door_world_dir(
				other,
				dir_b
			)

			if normal_a.dot(normal_b) > -0.99:
				return _reject(
					"portas não estão voltadas uma para a outra: "
					+ _describe(room)
					+ " <-> "
					+ _describe(other)
				)

	# ========================================================
	# DISTÂNCIA MÍNIMA ENTRE SALAS GRANDES
	# ========================================================

	if not _validate_large_room_spacing():
		return false

	# ========================================================
	# SOBREPOSIÇÃO FINAL — TODOS OS PARES DE SALAS
	# ========================================================

	for i in range(plan.size()):

		var room_a: GenRoom = plan[i]

		if room_a.footprint.size() < 3:
			continue

		for j in range(i + 1, plan.size()):

			var room_b: GenRoom = plan[j]

			if room_b.footprint.size() < 3:
				continue

			if not room_a.bounds.grow(
				room_clearance
			).intersects(room_b.bounds):
				continue

			var linked: bool = _are_linked(
				room_a.id,
				room_b.id
			)

			var terminal_pair: bool = (
				room_a.room_type == "terminal"
				or room_b.room_type == "terminal"
				or room_a.room_type == "upgrade"
				or room_b.room_type == "upgrade"
			)

			# ------------------------------------------------
			# SALAS NÃO CONECTADAS COM TERMINAIS
			# ------------------------------------------------

			if not linked and terminal_pair:

				var terminal_area: float = (
					_polygon_intersection_area(
						room_a.footprint,
						room_b.footprint
					)
				)

				if terminal_area > TERMINAL_OVERLAP_AREA_TOLERANCE:

					return _reject(
						"SOBREPOSIÇÃO COM TERMINAL: "
						+ _describe(room_a)
						+ " <-> "
						+ _describe(room_b)
						+ " | área="
						+ str(snappedf(terminal_area, 0.001))
					)

				continue

			# ------------------------------------------------
			# PREVENÇÃO OBRIGATÓRIA NO MODO FLEXÍVEL
			# Verifica também pares do caminho principal.
			# ------------------------------------------------

			if not prevent_room_overlap:

				if linked:
					continue

				var area: float = _polygon_intersection_area(
					room_a.footprint,
					room_b.footprint
				)

				var depth: float = _polygon_penetration(
					room_a.footprint,
					room_b.footprint
				)

				if (
					area > UNLINKED_OVERLAP_AREA_TOLERANCE
					or depth > UNLINKED_OVERLAP_DEPTH_LIMIT
				):

					return _reject(
						"SOBREPOSIÇÃO ENTRE SALAS NÃO CONECTADAS: "
						+ _describe(room_a)
						+ " <-> "
						+ _describe(room_b)
						+ " | área="
						+ str(snappedf(area, 0.001))
						+ " | penetração="
						+ str(snappedf(depth, 0.001))
					)

				continue

			# ------------------------------------------------
			# MODO ESTRITO: SAT E TOLERÂNCIAS EXISTENTES
			# ------------------------------------------------

			var depth: float = _polygon_penetration(
				room_a.footprint,
				room_b.footprint
			)

			var allowed_depth: float = _pair_limit(
				room_a,
				room_b
			)

			if depth > allowed_depth:

				return _reject(
					"sala "
					+ _describe(room_a)
					+ " sobrepõe "
					+ _describe(room_b)
					+ " (penetração "
					+ str(snappedf(depth, 0.001))
					+ ")"
				)

	# ========================================================
	# CONECTIVIDADE: START -> TODAS AS SALAS
	# ========================================================

	var visited: Array[bool] = []

	for i in range(plan.size()):
		visited.append(false)

	var queue: Array[int] = [0]

	visited[0] = true

	var visited_count: int = 1

	while not queue.is_empty():

		var current_id: int = queue[0]
		queue.remove_at(0)

		var current: GenRoom = plan[current_id]

		for key in current.neighbors.keys():

			var next_id: int = int(
				current.neighbors[key]
			)

			if next_id < 0 or next_id >= plan.size():
				return _reject(
					"ligação aponta para sala inexistente: "
					+ str(next_id)
				)

			if not visited[next_id]:

				visited[next_id] = true
				visited_count += 1

				queue.append(next_id)

	if visited_count != plan.size():
		return _reject(
			"mapa desconexo: "
			+ str(visited_count)
			+ "/"
			+ str(plan.size())
			+ " salas alcançáveis a partir do START"
		)

	# ========================================================
	# GARANTIR CAMINHO PRINCIPAL ATÉ O BOSS
	# ========================================================

	if main_chain_ids.is_empty():
		return _reject(
			"caminho principal vazio"
		)

	var last_chain_id: int = main_chain_ids[
		main_chain_ids.size() - 1
	]

	if (
		last_chain_id < 0
		or last_chain_id >= plan.size()
	):
		return _reject(
			"ID inválido no fim do caminho principal"
		)

	if (
		plan[last_chain_id].room_type != "boss"
		or not visited[last_chain_id]
	):
		return _reject(
			"BOSS não está no fim do caminho principal"
		)

	for i in range(main_chain_ids.size() - 1):

		if not _are_linked(
			main_chain_ids[i],
			main_chain_ids[i + 1]
		):
			return _reject(
				"caminho principal interrompido no passo "
				+ str(i)
			)

	_log("MAPA VÁLIDO (plano)")

	return true

# ============================================================
# MATERIALIZAÇÃO (só planos válidos chegam aqui)
# ============================================================

# Converte o plano matemático em nós reais, valida o mundo instanciado
# novamente e só então cria o jogador.
func _finalize_plan(final_plan: Array[GenRoom], seed_mapa: int) -> bool:

	_log("INSTANCIANDO %d salas..." % final_plan.size())

	clear_generation()

	if not _materialize_plan(final_plan):

		clear_generation()
		return false

	if not _validate_live_world():

		clear_generation()
		return false

	# Restaura o estado salvo das salas antes de criar o jogador.
	_restaurar_progresso_salas()

	_instanciar_loja_unica(seed_mapa)

	if debug_draw_footprints:
		_draw_debug_footprints()

	_banner("MAPA GERADO COM SUCESSO")

	_log("Salas totais: %d" % spawned_rooms.size())
	_log("Salas grandes: %d" % (count_room_type("main") + count_room_type("boss")))
	_log("Salas pequenas: %d" % (
		count_room_type("start")
		+ count_room_type("corridor")
		+ count_room_type("branch")
		+ count_room_type("terminal")
	))
	_log("START: 1 | MAIN: %d | BOSS: %d | CORREDORES: %d | BRANCHES: %d | TERMINAIS: %d" % [
		count_room_type("main"),
		count_room_type("boss"),
		count_room_type("corridor"),
		count_room_type("branch"),
		count_room_type("terminal")
	])

	spawn_player()

	return true

func _draw_debug_footprints() -> void:

	for room in spawned_rooms:

		if not room_footprints.has(room):
			continue

		var footprint: PackedVector2Array = room_footprints[room]

		if footprint.size() < 3:
			continue

		# Descobre o tipo da sala usando os dados do gerador.
		var room_id: int = int(room_ids.get(room, -1))
		var room_data: Dictionary = map.get(room_id, {})
		var room_type: String = str(room_data.get("type", ""))

		# Identifica boss-link pelo caminho da cena original.
		var boss_link_prefix: String = (
			boss_link_rooms_path.trim_suffix("/") + "/"
		)

		var is_boss_link: bool = (
			room.scene_file_path.begins_with(boss_link_prefix)
		)

		# Material exclusivo para cada sala.
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.no_depth_test = true

		# Define as cores do debug.
		if room_type == "boss":
			material.albedo_color = Color(0.1, 0.3, 1.0) # Azul

		elif is_boss_link:
			material.albedo_color = Color(1.0, 0.2, 0.6) # Rosa

		elif room_type == "upgrade":
			material.albedo_color = Color(1.0, 0.85, 0.0) # Amarelo

		elif main_chain_ids.has(room_id):
			material.albedo_color = Color(0.1, 1.0, 0.1) # Verde

		else:
			material.albedo_color = Color(1.0, 0.1, 0.1) # Vermelho

		var height: float = room.global_position.y + 0.3
		var immediate: ImmediateMesh = ImmediateMesh.new()

		immediate.surface_begin(
			Mesh.PRIMITIVE_LINE_STRIP,
			material
		)

		for pt in footprint:
			immediate.surface_add_vertex(
				Vector3(pt.x, height, pt.y)
			)

		immediate.surface_add_vertex(
			Vector3(footprint[0].x, height, footprint[0].y)
		)

		immediate.surface_end()

		var outline: MeshInstance3D = MeshInstance3D.new()
		outline.name = "DebugFootprint_" + str(room.name)
		outline.mesh = immediate
		outline.top_level = true

		generated_root.add_child(outline)

func _room_node_name(room_type: String, index: int) -> String:

	match room_type:
		"start":
			return "Room_Start"
		"boss":
			return "Room_Boss"
		"main":
			return "Room_Main_" + str(index)
		"corridor":
			return "Room_Corridor_" + str(index)
		"branch":
			return "Room_Branch_" + str(index)
		"terminal":
			return "Room_Terminal_" + str(index)

	return "Room_" + room_type + "_" + str(index)

func _materialize_plan(source: Array[GenRoom]) -> bool:

	var counters: Dictionary = {}

	for planned in source:

		var room: Room = planned.template.scene.instantiate() as Room

		if room == null:

			push_error("Falha ao instanciar " + planned.template.path)
			return false

		generated_root.add_child(room)

		room.transform = planned.xform

		var type_index: int = int(counters.get(planned.room_type, 0)) + 1
		counters[planned.room_type] = type_index

		room.name = _room_node_name(planned.room_type, type_index)

		register_room(room, planned.room_type)

	for planned in source:

		var room_node: Room = spawned_rooms[planned.id]

		var door_state: Dictionary = used_doors[room_node]
		var links: Dictionary = {}

		for key in planned.neighbors.keys():

			door_state[str(key)] = true

			links[str(key)] = {
				"id": int(planned.neighbors[key]),
				"door": str(planned.neighbor_doors[key]),
				"loop": planned.loop_links.has(key)
			}

		var entry: Dictionary = map[planned.id]
		entry["links"] = links

	for room_node in spawned_rooms:
		room_footprints[room_node] = get_room_footprint(room_node)

	return true


# ============================================================
# VALIDAÇÃO DO MUNDO INSTANCIADO (independente do planejamento)
# ============================================================

func _live_door_overhang(room_id: int, direction: String) -> float:

	var room: Room = room_instances[room_id] as Room
	var door: Marker3D = get_door(room, direction)

	if door == null or not room_footprints.has(room):
		return 0.0

	var local_dir: Vector3 = DIRECTION_VECTORS[direction]
	var outward: Vector3 = (room.global_transform.basis * local_dir).normalized()

	var footprint: PackedVector2Array = room_footprints[room]

	var raw: float = _overhang(
		footprint,
		Vector2(door.global_position.x, door.global_position.z),
		Vector2(outward.x, outward.z)
	)

	return minf(raw, MAX_DOOR_OVERHANG)

func _live_pair_limit(index_a: int, index_b: int) -> float:
	var entry: Dictionary = map[index_a]
	var links: Dictionary = entry["links"]

	for dir_key in links.keys():

		var link: Dictionary = links[dir_key]

		if int(link["id"]) == index_b:
			# Loops no mundo instanciado também ganham tolerância zero para invasão de malha
			if bool(link.get("loop", false)):
				return collision_inset
			return collision_inset + _live_link_allowance(index_a, index_b)

	return collision_inset - room_clearance

func _live_link_allowance(index_a: int, index_b: int) -> float:

	var best: float = 0.0

	var entry: Dictionary = map[index_a]
	var links: Dictionary = entry["links"]

	for dir_key in links.keys():

		var link: Dictionary = links[dir_key]

		if int(link["id"]) != index_b:
			continue

		best = maxf(
			best,
			_live_door_overhang(index_a, str(dir_key))
			+ _live_door_overhang(index_b, str(link["door"]))
		)

	return best


# Validação equivalente à do plano, mas usando as pegadas reais das salas
# já instanciadas. Isso pega diferenças entre o template e a cena real.
func _validate_live_large_room_spacing() -> bool:

	if not enforce_large_room_spacing and not enforce_large_small_spacing:
		return true

	for i in range(spawned_rooms.size()):

		for j in range(i + 1, spawned_rooms.size()):

			var room_a: Room = spawned_rooms[i]
			var room_b: Room = spawned_rooms[j]

			if _live_rooms_are_linked(room_a, room_b):
				continue

			var type_a: String = get_room_type(room_a)
			var type_b: String = get_room_type(room_b)

			var a_large: bool = (
				type_a == "main"
				or type_a == "boss"
			)

			var b_large: bool = (
				type_b == "main"
				or type_b == "boss"
			)

			var required_gap: float = 0.0

			# GRANDE <-> GRANDE
			if a_large and b_large:

				required_gap = _large_room_gap()

			# GRANDE <-> PEQUENA
			elif a_large != b_large:

				required_gap = _large_small_gap()

			# PEQUENA <-> PEQUENA
			else:

				# Permitimos agrupamento.
				required_gap = 0.0

			if required_gap <= 0.0:
				continue

			var bounds_a: Rect2 = _polygon_bounds(
				room_footprints[room_a]
			)

			var bounds_b: Rect2 = _polygon_bounds(
				room_footprints[room_b]
			)

			var gap: float = _bounds_gap(
				bounds_a,
				bounds_b
			)

			if gap + 0.001 < required_gap:

				return _reject(
					"espaçamento real insuficiente: "
					+ str(room_a.name)
					+ " <-> "
					+ str(room_b.name)
					+ " | gap="
					+ str(snappedf(gap, 0.001))
					+ " | mínimo="
					+ str(snappedf(required_gap, 0.001))
				)

	return true

func _live_rooms_are_linked(room_a: Room, room_b: Room) -> bool:

	if room_a == null or room_b == null:
		return false

	if not room_ids.has(room_a) or not room_ids.has(room_b):
		return false

	var id_a: int = int(room_ids[room_a])
	var id_b: int = int(room_ids[room_b])

	if not map.has(id_a):
		return false

	var entry: Dictionary = map[id_a]
	var links: Dictionary = entry.get("links", {})

	for key in links.keys():
		var link: Dictionary = links[key]
		if int(link.get("id", -1)) == id_b:
			return true

	return false

func _validate_live_world() -> bool:

	_log("VALIDANDO MUNDO INSTANCIADO")

	# ========================================================
	# VALIDAR EXISTÊNCIA E TRANSFORMAÇÕES DAS SALAS
	# ========================================================

	for room in spawned_rooms:

		if room == null:
			return _reject("sala nula no mundo")

		if not room.global_transform.is_finite():
			return _reject(
				"transformação inválida em " + str(room.name)
			)

		if not validate_room_doors(room):
			return _reject(
				"portas inconsistentes em " + str(room.name)
			)

	# ========================================================
	# TRAVA ANTI-DUPLICAÇÃO REAL
	# ========================================================

	for i in range(spawned_rooms.size()):

		var ra: Room = spawned_rooms[i]

		for j in range(i + 1, spawned_rooms.size()):

			var rb: Room = spawned_rooms[j]

			if ra.global_transform.origin.distance_to(
				rb.global_transform.origin
			) < 1.0:

				return _reject(
					"salas reais duplicadas ou sobrepostas: "
					+ str(ra.name)
					+ " e "
					+ str(rb.name)
				)

	# ========================================================
	# DISTÂNCIA MÍNIMA ENTRE SALAS GRANDES
	# ========================================================

	if not _validate_live_large_room_spacing():
		return false

	# ========================================================
	# VALIDAR LIGAÇÕES REAIS ENTRE AS PORTAS
	# ========================================================

	for key in map.keys():

		var entry: Dictionary = map[key]

		var room_a: Room = entry["room"] as Room
		var links: Dictionary = entry["links"]

		for dir_key in links.keys():

			var dir_a: String = str(dir_key)
			var link: Dictionary = links[dir_key]

			var room_b: Room = (
				room_instances[int(link["id"])] as Room
			)

			var dir_b: String = str(link["door"])
			var is_loop: bool = bool(link["loop"])

			if room_a == null or room_b == null:
				return _reject(
					"sala ausente em uma ligação do mapa"
				)

			var door_a: Marker3D = get_door(room_a, dir_a)
			var door_b: Marker3D = get_door(room_b, dir_b)

			if door_a == null or door_b == null:
				return _reject(
					"marcador ausente entre "
					+ str(room_a.name)
					+ " e "
					+ str(room_b.name)
				)

			var pos_a: Vector3 = door_a.global_position
			var pos_b: Vector3 = door_b.global_position

			var gap: float = Vector2(
				pos_a.x - pos_b.x,
				pos_a.z - pos_b.z
			).length()

			var allowed: float = DOOR_ALIGNMENT_EPSILON

			if is_loop:
				allowed = (
					loop_connection_tolerance
					+ DOOR_ALIGNMENT_EPSILON
				)

			if gap > allowed:
				return _reject(
					"portas reais desalinhadas ("
					+ str(snappedf(gap, 0.001))
					+ ") entre "
					+ str(room_a.name)
					+ " e "
					+ str(room_b.name)
				)

			var local_a: Vector3 = DIRECTION_VECTORS[dir_a]
			var local_b: Vector3 = DIRECTION_VECTORS[dir_b]

			var world_a: Vector3 = (
				room_a.global_transform.basis * local_a
			).normalized()

			var world_b: Vector3 = (
				room_b.global_transform.basis * local_b
			).normalized()

			if world_a.dot(world_b) > -0.99:
				return _reject(
					"portas reais não estão frente a frente: "
					+ str(room_a.name)
					+ " <-> "
					+ str(room_b.name)
				)

	# ========================================================
	# VALIDAR PEGADAS REAIS E SOBREPOSIÇÕES
	# ========================================================
	#
	# Pares ligados:
	#   Validar a penetração permitida pelo SAT.
	#
	# Pares não ligados na rede secundária:
	#   Área máxima de 0.001.
	#
	# Pares não ligados envolvendo terminais:
	#   Usar TERMINAL_OVERLAP_AREA_TOLERANCE.
	# ========================================================

	for i in range(spawned_rooms.size()):

		var room_a: Room = spawned_rooms[i]
		var type_a: String = get_room_type(room_a)

		if not room_footprints.has(room_a):
			return _reject(
				"pegada ausente para a sala "
				+ str(room_a.name)
			)

		var fp_a: PackedVector2Array = room_footprints[room_a]

		if fp_a.size() < 3:
			return _reject(
				"pegada inválida para a sala "
				+ str(room_a.name)
			)

		var id_a: int = int(room_ids.get(room_a, -1))

		var room_a_on_main: bool = main_chain_ids.has(id_a)

		for j in range(i + 1, spawned_rooms.size()):

			var room_b: Room = spawned_rooms[j]
			var type_b: String = get_room_type(room_b)

			var id_b: int = int(room_ids.get(room_b, -1))

			var room_b_on_main: bool = main_chain_ids.has(id_b)

			var involves_secondary_path: bool = (
				not room_a_on_main
				or not room_b_on_main
			)

			if not room_footprints.has(room_b):
				return _reject(
					"pegada ausente para a sala "
					+ str(room_b.name)
				)

			var fp_b: PackedVector2Array = room_footprints[room_b]

			if fp_b.size() < 3:
				return _reject(
					"pegada inválida para a sala "
					+ str(room_b.name)
				)

			# -----------------------------------------------
			# SALAS LIGADAS DIRETAMENTE
			# -----------------------------------------------

			if _live_rooms_are_linked(room_a, room_b):

				var linked_depth: float = _polygon_penetration(
					fp_a,
					fp_b
				)

				var linked_limit: float = _live_pair_limit(
					i,
					j
				)

				if linked_depth > linked_limit:
					return _reject(
						"SOBREPOSIÇÃO EXCESSIVA ENTRE SALAS CONECTADAS: "
						+ str(room_a.name)
						+ " <-> "
						+ str(room_b.name)
						+ " | penetração="
						+ str(snappedf(linked_depth, 0.001))
						+ " | limite="
						+ str(snappedf(linked_limit, 0.001))
					)

				continue

			# -----------------------------------------------
			# SALAS NÃO CONECTADAS
			# -----------------------------------------------

			var intersection_area: float = _polygon_intersection_area(
				fp_a,
				fp_b
			)

			var allowed_area: float = UNLINKED_OVERLAP_AREA_TOLERANCE

			if (
				type_a == "terminal"
				or type_b == "terminal"
			):
				allowed_area = TERMINAL_OVERLAP_AREA_TOLERANCE

			var depth: float = _polygon_penetration(
				fp_a,
				fp_b
			)

			if (
				intersection_area > allowed_area
				or (
					not prevent_room_overlap
					and depth > UNLINKED_OVERLAP_DEPTH_LIMIT
				)
			):

				return _reject(
					"SOBREPOSIÇÃO ENTRE SALAS NÃO CONECTADAS: "
					+ str(room_a.name)
					+ " <-> "
					+ str(room_b.name)
					+ " | área="
					+ str(snappedf(intersection_area, 0.001))
					+ " | penetração="
					+ str(snappedf(depth, 0.001))
				)

	# ========================================================
	# TODAS AS PORTAS DEVEM ESTAR FECHADAS
	# ========================================================

	var free_doors: int = count_all_free_doors()

	if free_doors > 0:
		return _reject(
			str(free_doors) + " porta(s) ainda abertas"
		)

	# ========================================================
	# VALIDAR SPAWN DO JOGADOR
	# ========================================================

	var start_room: Room = _get_start_room()

	if start_room == null:
		return _reject("sala START não encontrada")

	if not (
		start_room.get_node_or_null(
			"SpawnPoints/PlayerSpawns/PlayerSpawn1"
		) is Node3D
	):
		return _reject(
			"PlayerSpawn1 não encontrado na sala START"
		)
	_debug_report_live_overlaps()
	_log("MUNDO INSTANCIADO VÁLIDO")

	return true

func _debug_report_live_overlaps() -> void:

	_log("========== DIAGNÓSTICO DE SOBREPOSIÇÕES ==========")

	var found: int = 0

	for i in range(spawned_rooms.size()):

		var room_a: Room = spawned_rooms[i]

		if room_a == null:
			continue

		if not room_footprints.has(room_a):
			continue

		var fp_a: PackedVector2Array = room_footprints[room_a]

		if fp_a.size() < 3:
			continue

		for j in range(i + 1, spawned_rooms.size()):

			var room_b: Room = spawned_rooms[j]

			if room_b == null:
				continue

			if not room_footprints.has(room_b):
				continue

			var fp_b: PackedVector2Array = room_footprints[room_b]

			if fp_b.size() < 3:
				continue

			var linked: bool = _live_rooms_are_linked(
				room_a,
				room_b
			)

			var intersection_area: float = (
				_polygon_intersection_area(fp_a, fp_b)
			)

			var penetration: float = _polygon_penetration(
				fp_a,
				fp_b
			)

			# Imprime interseções relevantes, inclusive as
			# pequenas que atualmente são permitidas.
			if (
				intersection_area > 0.001
				or (linked and penetration > 0.001)
			):

				found += 1

				_log(
					"DIAG SOBREPOSIÇÃO #%d: %s <-> %s"
					% [
						found,
						str(room_a.name),
						str(room_b.name)
					]
				)

				_log(
					"  conectadas=%s | tipos=%s/%s"
					% [
						str(linked),
						get_room_type(room_a),
						get_room_type(room_b)
					]
				)

				_log(
					"  área=%.4f | penetração=%.4f"
					% [
						intersection_area,
						penetration
					]
				)

	if found == 0:
		_log(
			"Nenhuma interseção significativa encontrada "
			+ "nas pegadas calculadas."
		)

	_log("========== FIM DO DIAGNÓSTICO ==========")
# ============================================================
# LIMPAR GERAÇÃO
# ============================================================

func clear_generation() -> void:

	_definir_mapa_suspenso_para_boss(false)
	if is_instance_valid(_door_highlights):
		_door_highlights.limpar()

	loja_instancia = null
	sala_loja_id = -1

	_spawn_player_pendente = false
	set_physics_process(false)

	spawned_rooms.clear()
	room_instances.clear()
	room_ids.clear()
	used_doors.clear()
	map.clear()
	room_footprints.clear()

	next_room_id = 0

	if player != null and is_instance_valid(player):
		player.queue_free()

	player = null
	current_room = null

	if generated_root != null:

		for child in generated_root.get_children():
			child.free()


# ============================================================
# REGISTRO DE SALAS (mundo instanciado)
# ============================================================

func register_room(
	room: Room,
	room_type: String
	) -> void:

	if room == null:
		return

	var id: int = next_room_id
	next_room_id += 1

	spawned_rooms.append(room)

	room_instances[id] = room
	room_ids[room] = id

	initialize_doors(room)

	map[id] = {
		"id": id,
		"type": room_type,
		"room": room,
		"connections": room.connections,
		"links": {}
	}
	
	# Conecta a sala ao sistema de persistência.
	room.configurar_persistencia(self, id)

# ============================================================
# PROGRESSO PERSISTENTE DAS SALAS
# ============================================================

func salvar_progresso_sala(
	room_id: int,
	explorada: bool,
	limpa: bool
	) -> void:

	if room_id < 0:
		return

	var run_data: Variant = Global.save_data.get("run", {})
	if not run_data is Dictionary:
		run_data = {}

	var progresso: Variant = run_data.get("room_progress", {})
	if not progresso is Dictionary:
		progresso = {}

	# Usa o ID como texto para armazenamento no JSON.
	progresso[str(room_id)] = {
		"explored": explorada or limpa,
		"cleared": limpa
	}

	run_data["room_progress"] = progresso
	Global.save_data["run"] = run_data

	# Persiste a alteração no slot atual.
	if Global.current_slot >= 0:
		SaveManager.salvar(Global.current_slot)

func _restaurar_progresso_salas() -> void:

	var run_data: Variant = Global.save_data.get("run", {})
	if not run_data is Dictionary:
		return

	var progresso: Variant = run_data.get("room_progress", {})
	if not progresso is Dictionary:
		return

	for room in spawned_rooms:

		if room == null or not room_ids.has(room):
			continue

		var room_id: int = int(room_ids[room])

		var salvo: Variant = progresso.get(
			str(room_id),
			progresso.get(room_id, {})
		)

		if not salvo is Dictionary:
			continue

		room.aplicar_progresso_salvo(
			bool(salvo.get("explored", false)),
			bool(salvo.get("cleared", false))
		)


# ============================================================
# PORTAS (mundo instanciado)
# ============================================================

func initialize_doors(room: Room) -> void:

	if not used_doors.has(room):
		used_doors[room] = {}

	for direction in DIRECTIONS:
		used_doors[room][direction] = false

func get_door(
	room: Room,
	direction: String
	) -> Marker3D:

	if room == null:
		return null

	return _find_marker(_get_doors_node(room), direction)

func has_connection(
	room: Room,
	direction: String
	) -> bool:

	if room == null:
		return false

	if not DIRECTION_FLAGS.has(direction):
		return false

	var flag: int = DIRECTION_FLAGS[direction]

	return (room.connections & flag) != 0

func is_door_free(
	room: Room,
	direction: String
	) -> bool:

	if room == null:
		return false

	if not has_connection(room, direction):
		return false

	if get_door(room, direction) == null:
		return false

	if not used_doors.has(room):
		initialize_doors(room)

	return not used_doors[room][direction]

func use_door(
	room: Room,
	direction: String
	) -> void:

	if not used_doors.has(room):
		initialize_doors(room)

	used_doors[room][direction] = true

func get_free_directions(room: Room) -> Array[String]:

	var result: Array[String] = []

	for direction in DIRECTIONS:

		if is_door_free(room, direction):
			result.append(direction)

	return result

func count_doors(room: Room) -> int:

	var count: int = 0

	for direction in DIRECTIONS:

		if has_connection(room, direction):

			if get_door(room, direction) != null:
				count += 1

	return count

func validate_room_doors(room: Room) -> bool:

	if room == null:
		return false

	for direction in DIRECTIONS:

		if has_connection(room, direction):

			if get_door(room, direction) == null:

				push_warning(
					"Sala " + str(room.name)
					+ " possui conexão " + direction
					+ " mas não possui Marker3D correspondente."
				)

				return false

	return true


# ============================================================
# ÁREA FÍSICA (mundo instanciado)
# ============================================================

func get_room_collision_shape(room: Room) -> CollisionShape3D:

	var shapes: Array[CollisionShape3D] = _get_combat_shapes(room)

	if shapes.is_empty():
		return null

	return shapes[0]

# Polígono convexo X/Z global (cantos reais dos CollisionShape3D).
func get_room_footprint(room: Room) -> PackedVector2Array:

	if room == null:
		return PackedVector2Array()

	return _room_footprint(room, true)

func get_room_rect(room: Room) -> Rect2:

	return _polygon_bounds(get_room_footprint(room))


# ============================================================
# CONTADORES
# ============================================================

func count_room_type(room_type: String) -> int:

	var count: int = 0

	for room in spawned_rooms:

		if get_room_type(room) == room_type:
			count += 1

	return count

func get_room_type(room: Room) -> String:

	if room == null:
		return ""

	if not room_ids.has(room):
		return ""

	var room_id: int = int(room_ids[room])

	if not map.has(room_id):
		return ""

	var entry: Dictionary = map[room_id]

	return str(entry["type"])

func count_all_free_doors() -> int:

	var count: int = 0

	for room in spawned_rooms:

		if room == null:
			continue

		count += get_free_directions(room).size()

	return count

func _get_start_room() -> Room:

	for room in spawned_rooms:

		if get_room_type(room) == "start":
			return room

	return null


# ============================================================
# PLAYER
# ============================================================

func spawn_player() -> void:
	
	#temporario
	print("[W3D] Solicitação de spawn recebida.")
	print("[W3D] Árvore pausada: ", get_tree().paused)
	
	
	# As salas acabaram de ser criadas. Aguarda um passo de fisica
	# para consultar as colisoes do mapa antes de restaurar a posicao.
	_spawn_player_pendente = true
	set_physics_process(true)


func _physics_process(_delta: float) -> void:
	if not _spawn_player_pendente:
		return

	#temporario
	print("[W3D] PROCESSAMENTO DE FÍSICA EXECUTADO!")

	_spawn_player_pendente = false
	set_physics_process(false)
	_instanciar_player_com_spawn_seguro()


func _instanciar_player_com_spawn_seguro() -> void:
	if player_scene == null:
		push_warning("player_scene não foi definido.")
		LoadingScreen.ocultar()
		return

	var start_room: Room = _get_start_room()

	if start_room == null:
		push_error("Não foi possível encontrar a sala inicial.")
		LoadingScreen.ocultar()
		return

	var spawn_point: Node3D = start_room.get_node_or_null(
		"SpawnPoints/PlayerSpawns/PlayerSpawn1"
	) as Node3D

	if spawn_point == null:
		push_error("PlayerSpawn1 não encontrado na sala inicial.")
		LoadingScreen.ocultar()
		return

	# Cria o jogador.
	var instance: Node = player_scene.instantiate()
	player = instance as CharacterBody3D

	if player == null:
		push_error("player_scene não é CharacterBody3D.")
		if is_instance_valid(instance):
			instance.free()
		LoadingScreen.ocultar()
		return

	add_child(player)
	
	
	#temporario
	print("[PLAYER] Instanciado: ", player.is_inside_tree())
	print("[PLAYER] Posição: ", player.global_position)
	print("[PLAYER] Grupo Player3d: ", player.is_in_group("Player3d"))

	# Define primeiro a posição inicial da sala.
	player.global_transform = spawn_point.global_transform

	# Consulta a posição registrada no save.
	var run_data: Dictionary = Global.save_data.get("run", {})
	var andar_data: Dictionary = run_data.get("andar", {})
	var posicao_salva: Variant = andar_data.get("posicao", {})
	var posicao_restaurada: Variant = _validar_posicao_salva(posicao_salva)

	if posicao_restaurada is Vector3:
		player.global_position = posicao_restaurada
		print("Save: posição segura restaurada: ", player.global_position)
	else:
		if posicao_salva is Dictionary and not posicao_salva.is_empty():
			push_warning(
				"Save: posição sem apoio seguro no mapa atual. "
				+ "Usando o spawn inicial."
			)
		print(
			"Usando spawn inicial: ",
			player.global_position
		)

	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()

	# Substitui apenas a posicao em memoria. O proximo salvamento
	# registra o local seguro, mantendo os outros dados da partida.
	andar_data["posicao"] = {
		"x": player.global_position.x,
		"y": player.global_position.y,
		"z": player.global_position.z
	}
	run_data["andar"] = andar_data
	Global.save_data["run"] = run_data

	# Identifica a sala em que o jogador apareceu.
	current_room = find_room_at_position(player.global_position)

	if current_room == null:
		current_room = start_room

	# Ativa a câmera da sala atual, caso ela tenha esse método.
	if current_room.has_method("ativar_camera"):
		current_room.ativar_camera()

	_marcar_sala_sem_combate_explorada(current_room)
	_atualizar_destaques_portas()
	LoadingScreen.finalizar()


func _validar_posicao_salva(dados: Variant) -> Variant:
	if not dados is Dictionary:
		return null

	for eixo in ["x", "y", "z"]:
		if not dados.has(eixo):
			return null
		if typeof(dados[eixo]) != TYPE_INT and typeof(dados[eixo]) != TYPE_FLOAT:
			return null

	var posicao := Vector3(float(dados["x"]), float(dados["y"]), float(dados["z"]))
	if not posicao.is_finite():
		return null

	# Testa o corpo inteiro do jogador, incluindo seu tamanho e offset.
	# A pequena elevacao permite acomodar diferencas minimas no piso.
	var teste: Transform3D = player.global_transform
	teste.origin = posicao + Vector3.UP * 0.1

	# Rejeita posicoes dentro de paredes, do piso ou de outros corpos.
	# Sem margem extra, um simples contato lateral nao invalida o save.
	if player.test_move(teste, Vector3.ZERO, null, 0.0, true):
		return null

	var apoio := KinematicCollision3D.new()
	if not player.test_move(teste, Vector3.DOWN * 0.6, apoio, player.safe_margin, false, 4):
		return null

	var encontrou_chao: bool = false
	for indice in range(apoio.get_collision_count()):
		if (
			apoio.get_collider(indice) is StaticBody3D
			and apoio.get_normal(indice).dot(Vector3.UP) >= cos(player.floor_max_angle)
		):
			encontrou_chao = true
			break

	if not encontrou_chao:
		return null

	# Posiciona junto ao apoio encontrado, com uma pequena folga.
	return teste.origin + apoio.get_travel() + Vector3.UP * 0.01


# ============================================================
# DETECÇÃO DA SALA DO PLAYER
# ============================================================

func _process(delta: float) -> void:

	if not is_instance_valid(player):
		_definir_mapa_suspenso_para_boss(false)
		if is_instance_valid(_door_highlights):
			_door_highlights.limpar()
		return

	room_check_timer += delta

	if room_check_timer < 0.1:
		return

	room_check_timer = 0.0

	if _jogador_na_arena_boss():
		# A arena final e instanciada fora de GeneratedMap. Nao ha motivo
		# para renderizar, animar ou simular as salas da exploracao durante a luta.
		_definir_mapa_suspenso_para_boss(true)
		if is_instance_valid(_door_highlights):
			_door_highlights.limpar()
		return

	var new_room: Room = find_room_at_position(player.global_position)

	if new_room == null:
		# A arena do boss fica fora do mapa gerado, sem saídas para destacar.
		if is_instance_valid(_door_highlights):
			_door_highlights.limpar()
		return

	var saiu_da_arena: bool = _mapa_suspenso_para_boss
	_definir_mapa_suspenso_para_boss(false)

	if new_room == current_room:
		if saiu_da_arena and current_room.has_method("ativar_camera"):
			current_room.ativar_camera()
		_atualizar_destaques_portas()
		return

	if current_room != null:

		if current_room.has_method("desativar_camera"):
			current_room.desativar_camera()

	current_room = new_room

	if current_room.has_method("ativar_camera"):
		current_room.ativar_camera()

	_marcar_sala_sem_combate_explorada(current_room)
	_atualizar_destaques_portas()


func _jogador_na_arena_boss() -> bool:
	if not is_instance_valid(generated_root) or not is_instance_valid(player):
		return false
	var camera := get_viewport().get_camera_3d()
	if not is_instance_valid(camera) or not is_instance_valid(camera.get_parent()):
		return false
	var arena := camera.get_parent().get_parent() as Room
	if not is_instance_valid(arena) or arena.victory_scene == null:
		return false
	# Nunca suspende a arvore que possui o jogador ou a propria arena.
	if generated_root.is_ancestor_of(arena) or generated_root.is_ancestor_of(player):
		return false
	return is_instance_valid(arena.combat_area) and arena.combat_area.overlaps_body(player)


func _definir_mapa_suspenso_para_boss(suspender: bool) -> void:
	if not is_instance_valid(generated_root) or suspender == _mapa_suspenso_para_boss:
		return
	if suspender:
		_mapa_visivel_anterior = generated_root.visible
		_mapa_process_mode_anterior = generated_root.process_mode
		generated_root.hide()
		generated_root.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		# Permite retornar via debug e regenerar uma run sem perder estados.
		generated_root.process_mode = _mapa_process_mode_anterior
		generated_root.visible = _mapa_visivel_anterior
	_mapa_suspenso_para_boss = suspender


# ============================================================
# ACESSIBILIDADE: DESTAQUE DE SAÍDAS
# ============================================================

func _inicializar_destaques_portas() -> void:
	_door_highlights = DOOR_HIGHLIGHTS.new()
	_door_highlights.name = "DestaquePortas"
	add_child(_door_highlights)
	SettingsManager.highlight_unexplored_doors_changed.connect(_on_door_highlights_changed)


func _marcar_sala_sem_combate_explorada(room: Room) -> void:
	# Salas iniciais, terminais e lojas podem não ter RoomTrigger.
	# A entrada já conta como conclusão nesses casos.
	if is_instance_valid(room) and not DOOR_HIGHLIGHTS.tem_combate(room):
		room.marcar_explorada()


func _on_door_highlights_changed(_enabled: bool) -> void:
	# O sinal também é emitido no menu de pausa.
	_atualizar_destaques_portas()


func _atualizar_destaques_portas() -> void:
	if not is_instance_valid(_door_highlights):
		return

	if (
		not SettingsManager.highlight_unexplored_doors
		or not is_instance_valid(player)
		or not is_instance_valid(current_room)
		or not is_position_inside_room(current_room, player.global_position)
	):
		_door_highlights.limpar()
		return

	var entry: Dictionary = map.get(current_room.room_id, {})
	var links: Dictionary = entry.get("links", {})
	var portas: Dictionary = {}

	# Só considera conexões reais (não os marcadores das paredes cegas).
	for direction in links.keys():
		var link: Dictionary = links[direction]
		var destino := room_instances.get(int(link.get("id", -1))) as Room
		if not is_instance_valid(destino) or DOOR_HIGHLIGHTS.sala_concluida(destino):
			continue
		var marker := get_door(current_room, str(direction))
		if is_instance_valid(marker):
			portas[str(direction)] = marker

	_door_highlights.atualizar(current_room, portas)


func find_room_at_position(world_pos: Vector3) -> Room:

	for room in spawned_rooms:

		if room == null:
			continue

		if is_position_inside_room(room, world_pos):
			return room

	return null

func is_position_inside_room(
	room: Room,
	world_pos: Vector3
	) -> bool:

	var footprint: PackedVector2Array = PackedVector2Array()

	if room_footprints.has(room):
		footprint = room_footprints[room]
	else:
		footprint = get_room_footprint(room)

	if footprint.size() < 3:
		return false

	return Geometry2D.is_point_in_polygon(
		Vector2(world_pos.x, world_pos.z),
		footprint
	)


# ============================================================
# LOJA DO ANDAR
# ============================================================

func _instanciar_loja_unica(seed_mapa: int) -> void:
	# A loja é filha de uma sala: clear_generation() também a remove.
	if is_instance_valid(loja_instancia):
		return
	if loja_scene == null:
		push_warning("Loja: atribua LojaMundo.tscn em Loja Scene.")
		return

	var candidatas: Array[Room] = []
	for sala in spawned_rooms:
		# A loja não ocupa START, UPGRADE nem as salas especiais do boss.
		if get_room_type(sala) not in ["main", "corridor", "branch", "terminal"]:
			continue
		if sala.is_boss_link:
			continue
		# Evita disputar a mesma interação com uma mesa de melhorias.
		if sala.get_node_or_null("MesaMelhorias/AreaInteracao") != null:
			continue
		if sala.get_node_or_null(loja_spawn_path) is Marker3D:
			candidatas.append(sala)

	if candidatas.is_empty():
		push_warning(
			"Loja: nenhuma sala comum gerada possui um Marker3D chamado '%s'. "
			% str(loja_spawn_path)
			+ "Adicione esse marcador aos modelos de salas elegíveis."
		)
		return

	# RNG exclusivo: o sorteio da loja não altera o planejamento do mapa.
	# A mesma seed e os mesmos modelos geram a mesma escolha ao carregar.
	var rng_loja: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_loja.seed = seed_mapa ^ 0x4C4F4A41
	var indice: int = rng_loja.randi_range(0, candidatas.size() - 1)
	var sala_escolhida: Room = candidatas[indice]
	var ponto: Marker3D = sala_escolhida.get_node(loja_spawn_path) as Marker3D

	var instancia: Node = loja_scene.instantiate()
	if not instancia is Node3D or not instancia.has_method("configurar_sala"):
		push_error("Loja: use a cena LojaMundo.tscn fornecida no pacote.")
		instancia.free()
		return

	loja_instancia = instancia as Node3D
	loja_instancia.name = "LojaMundo"
	loja_instancia.call("configurar_sala", sala_escolhida)
	# Converte também marcadores aninhados, caso Loja Spawn Path seja editado.
	loja_instancia.transform = _transform_relative_to(ponto, sala_escolhida)
	sala_escolhida.add_child(loja_instancia)
	sala_loja_id = sala_escolhida.room_id
	_log("Loja criada em %s (ID %d)." % [sala_escolhida.name, sala_loja_id])
