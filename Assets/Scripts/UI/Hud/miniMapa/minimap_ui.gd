extends Control
class_name MinimapUI


# ============================================================
# CONFIGURAÇÕES DO MINIMAPA
# ============================================================

@export_category("Minimapa")

@export var compact_panel_size: Vector2 = Vector2(256.0, 256.0)

@export var show_adjacent_rooms: bool = true

@export_range(0.05, 1.0, 0.05)
var update_interval: float = 0.12

@export var room_size: Vector2 = Vector2(22.0, 22.0)
@export var room_gap: Vector2 = Vector2(1.0, 1.0)


# ============================================================
# TAMANHO DAS SALAS
# ============================================================

@export_category("Tamanho das salas")

@export_range(1.0, 2.0, 0.05)
var large_room_scale: float = 1.25

@export_range(1.0, 2.2, 0.1)
var boss_room_scale: float = 1.40


# ============================================================
# SPRITES DAS SALAS
# APENAS QUATRO CATEGORIAS
# ============================================================

@export_category("Sprites das salas")

@export var sprite_start: Texture2D
@export var sprite_large_room: Texture2D
@export var sprite_corridor: Texture2D
@export var sprite_boss: Texture2D


# ============================================================
# APARÊNCIA DOS SPRITES
# ============================================================

@export_category("Aparência dos sprites")

@export var draw_symbol_over_sprite: bool = false


# ============================================================
# MOLDURA PERSONALIZADA
# ============================================================

@export_category("Moldura personalizada")

@export var frame_texture: Texture2D

# Distância entre as bordas da moldura e a área do mapa.
# Ordem: esquerda, cima, direita, baixo.
# Valores em pixels da interface, não da imagem PNG.
@export var frame_content_inset: Vector4 = Vector4(
	22.0, 22.0, 22.0, 22.0
)


# ============================================================
# ZOOM E VISÃO GERAL
# ============================================================

@export_category("Zoom e visualização")

@export_range(0.1, 1.0, 0.05)
var zoom_step: float = 0.2

@export_range(0.5, 4.0, 0.1)
var min_zoom: float = 0.5

@export_range(1.1, 5.0, 0.1)
var max_zoom: float = 3.0

@export_range(1.0, 3.0, 0.1)
var initial_player_zoom: float = 1.4

@export_range(3.0, 10.0, 0.5)
var normal_view_room_count: float = 5.0

# ============================================================
# MARCADOR DA SALA ATUAL
# ============================================================

@export_category("Marcador da sala atual")

# Sprite opcional para indicar a posição do jogador no mapa.
@export var current_room_marker_texture: Texture2D

# Cor do ponto caso não exista sprite.
# Também funciona como tonalização do sprite personalizado.
@export var current_room_marker_color: Color = Color.WHITE

# Tamanho do marcador em relação ao tamanho da sala.
@export_range(0.1, 1.0, 0.05)
var current_room_marker_scale: float = 0.25

# ============================================================
# CORES
# ============================================================

const PANEL_COLOR := Color(0.035, 0.043, 0.055, 0.88)
const PANEL_BORDER := Color(0.37, 0.41, 0.47, 0.85)
const CURRENT_COLOR := Color(0.36, 0.91, 0.88, 1.0)
const TEXT_COLOR := Color(0.88, 0.90, 0.93, 1.0)
const MUTED_COLOR := Color(0.48, 0.52, 0.58, 1.0)

const MAP_CANVAS_SCRIPT = preload(
	"res://Assets/Scripts/UI/Hud/miniMapa/minimap_map_canvas.gd"
)


# ============================================================
# REFERÊNCIAS DO GERADOR
# ============================================================

var generator: WorldGenerator3D = null

var _poll_elapsed: float = 0.0

var _cached_rooms: Dictionary = {}
var _room_positions: Dictionary = {}
var _visited_ids: Dictionary = {}

var _current_room_id: int = -1


# ============================================================
# ELEMENTOS VISUAIS
# ============================================================

var _map_clip: Control = null
var _map_canvas: Control = null

# A moldura é uma TextureRect para preservar sua imagem PNG.
var _frame_overlay: TextureRect = null
var _frame_inner_background: ColorRect = null

# ============================================================
# BOTÕES PERSONALIZADOS
# ============================================================

var _controls: HBoxContainer = null

var _zoom_in_button: TextureButton = null
var _zoom_out_button: TextureButton = null
var _expand_button: TextureButton = null


# ============================================================
# ESTADO DO MAPA
# ============================================================

# true = visão geral da exploração.
# false = visualização focada na sala atual.
var _overview_mode: bool = false

var _zoom_level: float = 1.0
var _zoom_before_overview: float = 1.0


# ============================================================
# INICIALIZAÇÃO
# ============================================================

func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = compact_panel_size

	_zoom_level = clampf(
		initial_player_zoom,
		min_zoom,
		max_zoom
	)


	_apply_compact_layout()

	_create_map_canvas()
	_create_frame_overlay()
	_create_controls()

	if not resized.is_connected(_layout_children):
		resized.connect(_layout_children)

	_layout_children()

	generator = _find_generator(get_tree().current_scene)

	queue_redraw()


# ============================================================
# ATUALIZAÇÃO DO MAPA
# ============================================================

func _process(delta: float) -> void:
	_poll_elapsed += delta

	if _poll_elapsed < update_interval:
		return

	_poll_elapsed = 0.0

	if generator == null or not is_instance_valid(generator):
		generator = _find_generator(get_tree().current_scene)

		if generator == null:
			return

	var map_changed := _map_instances_changed()

	if map_changed:
		_rebuild_layout()

	var new_current_id := _get_current_room_id()
	var current_changed := new_current_id != _current_room_id

	if current_changed:
		_current_room_id = new_current_id

		if _current_room_id >= 0:
			_visited_ids[_current_room_id] = true

	if map_changed or current_changed:
		_request_map_redraw()


# ============================================================
# ENCONTRAR O GERADOR PROCEDURAL
# ============================================================

func _find_generator(node: Node) -> WorldGenerator3D:
	if node == null:
		return null

	if node is WorldGenerator3D:
		return node as WorldGenerator3D

	for child in node.get_children():
		var found := _find_generator(child)

		if found != null:
			return found

	return null


# ============================================================
# VERIFICAR ALTERAÇÕES NAS SALAS
# ============================================================

func _map_instances_changed() -> bool:
	if generator == null:
		return false

	if generator.map.size() != _cached_rooms.size():
		return true

	for key in generator.map.keys():
		var room_id := int(key)
		var entry: Dictionary = generator.map[key]
		var room_instance: Node = entry.get("room") as Node

		if not _cached_rooms.has(room_id):
			return true

		if _cached_rooms[room_id] != room_instance:
			return true

	return false


# ============================================================
# RECONSTRUIR O MAPA
# ============================================================

func _rebuild_layout() -> void:
	_cached_rooms.clear()
	_room_positions.clear()
	_visited_ids.clear()

	_current_room_id = -1

	if generator == null or generator.map.is_empty():
		_request_map_redraw()
		return

	for key in generator.map.keys():
		var room_id := int(key)
		var entry: Dictionary = generator.map[key]

		_cached_rooms[room_id] = entry.get("room")
		
		# Recupera as salas exploradas após carregar o save.
		var room_node: Room = entry.get("room") as Room

		if room_node != null and room_node.explored:
			_visited_ids[room_id] = true

	_build_logical_positions()

	_request_map_redraw()


# ============================================================
# POSIÇÕES LÓGICAS DAS SALAS
# ============================================================

func _build_logical_positions() -> void:
	# Começa na sala inicial e segue as conexões do gerador.
	var start_id := -1

	for key in generator.map.keys():
		var room_id := int(key)
		var entry: Dictionary = generator.map[key]

		if str(entry.get("type", "")).to_lower() == "start":
			start_id = room_id
			break

	if start_id == -1:
		return

	_room_positions[start_id] = Vector2i.ZERO

	var queue: Array[int] = [start_id]
	var queue_index := 0

	while queue_index < queue.size():
		var current_id: int = queue[queue_index]
		queue_index += 1

		if not generator.map.has(current_id):
			continue

		var entry: Dictionary = generator.map[current_id]
		var links: Dictionary = entry.get("links", {})

		for direction_key in links.keys():
			var link: Dictionary = links[direction_key]
			var next_id := int(link.get("id", -1))

			if next_id < 0:
				continue

			if not generator.map.has(next_id):
				continue

			var direction_offset := _direction_offset(
				str(direction_key)
			)

			if direction_offset == Vector2i.ZERO:
				continue

			if not _room_positions.has(next_id):
				_room_positions[next_id] = (
					_room_positions[current_id] + direction_offset
				)

				queue.append(next_id)


func _direction_offset(direction: String) -> Vector2i:
	match direction.to_lower():
		"north", "n":
			return Vector2i(0, -1)

		"east", "e":
			return Vector2i(1, 0)

		"south", "s":
			return Vector2i(0, 1)

		"west", "w":
			return Vector2i(-1, 0)

	return Vector2i.ZERO


# ============================================================
# SALA ATUAL DO JOGADOR
# ============================================================

func _get_current_room_id() -> int:
	if generator == null:
		return -1

	if generator.current_room == null:
		return -1

	if not generator.room_ids.has(generator.current_room):
		return -1

	return int(generator.room_ids[generator.current_room])


# ============================================================
# SALAS VISÍVEIS
# ============================================================

func _collect_visible_ids() -> Dictionary:
	var visible: Dictionary = {}

	if generator == null:
		return visible

	# IMPORTANTE:
	# A visão geral NÃO revela o mapa inteiro.
	# Ela usa exatamente a mesma regra de exploração do modo normal.

	for visited_key in _visited_ids.keys():
		var room_id := int(visited_key)

		if not generator.map.has(room_id):
			continue

		visible[room_id] = true

		if not show_adjacent_rooms:
			continue

		var entry: Dictionary = generator.map[room_id]
		var links: Dictionary = entry.get("links", {})

		for link_value in links.values():
			var link: Dictionary = link_value
			var neighbor_id := int(link.get("id", -1))

			if (
				generator.map.has(neighbor_id)
				and _room_positions.has(neighbor_id)
			):
				visible[neighbor_id] = true

	return visible


# ============================================================
# DESENHO DO PAINEL
# ============================================================

func _draw() -> void:
	var panel := _panel_rect()

	# Só desenha o fundo escuro quando NÃO existe moldura própria.
	# Com PNG personalizada, o mapa e o jogo aparecem através
	# das áreas transparentes da imagem.
	if frame_texture == null:
		draw_rect(panel, PANEL_COLOR, true)
		draw_rect(panel, PANEL_BORDER, false, 1.4)

		# O título é usado apenas no painel padrão.
		if not _overview_mode:
			draw_string(
				ThemeDB.fallback_font,
				Vector2(16.0, 22.0),
				"MAPA",
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				13,
				TEXT_COLOR
			)


# ============================================================
# CRIAR ÁREA DE DESENHO DO MAPA
# ============================================================

func _create_map_canvas() -> void:
	# Fundo escuro limitado à parte interna da moldura.
	_frame_inner_background = ColorRect.new()
	_frame_inner_background.name = "FrameInnerBackground"
	_frame_inner_background.color = PANEL_COLOR
	_frame_inner_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame_inner_background.visible = frame_texture != null

	add_child(_frame_inner_background)
	
	_map_clip = Control.new()
	_map_clip.name = "MapViewport"
	_map_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_clip.clip_contents = true



	add_child(_map_clip)

	_map_canvas = Control.new()
	_map_canvas.name = "MapCanvas"
	_map_canvas.set_script(MAP_CANVAS_SCRIPT)
	_map_canvas.set("minimap", self)
	_map_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_map_clip.add_child(_map_canvas)


# ============================================================
# CRIAR A MOLDURA PERSONALIZADA
# ============================================================

func _create_frame_overlay() -> void:
	_frame_overlay = TextureRect.new()
	_frame_overlay.name = "CustomFrame"
	_frame_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Ignora o tamanho original da textura, mas preserva a proporção.
	_frame_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_frame_overlay.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

	_frame_overlay.texture = frame_texture
	_frame_overlay.visible = frame_texture != null

	add_child(_frame_overlay)


# ============================================================
# CONECTAR OS BOTÕES CRIADOS NO EDITOR
# ============================================================

func _create_controls() -> void:
	_controls = get_node_or_null("Botoes") as HBoxContainer

	if _controls == null:
		push_error("Minimapa: nó Botoes não encontrado.")
		return

	_zoom_in_button = _controls.get_node_or_null(
		"BtnZoomMais"
	) as TextureButton

	_zoom_out_button = _controls.get_node_or_null(
		"BtnZoomMenos"
	) as TextureButton

	_expand_button = _controls.get_node_or_null(
		"BtnTelaCheia"
	) as TextureButton

	# Impede que a tecla Espaço ou Enter ativem os botões
	# por meio do foco do teclado.
	if _zoom_in_button != null:
		_zoom_in_button.focus_mode = Control.FOCUS_NONE

	if _zoom_out_button != null:
		_zoom_out_button.focus_mode = Control.FOCUS_NONE

	if _expand_button != null:
		_expand_button.focus_mode = Control.FOCUS_NONE


	if _zoom_in_button == null:
		push_error("Minimapa: BtnZoomMais não encontrado.")

	if _zoom_out_button == null:
		push_error("Minimapa: BtnZoomMenos não encontrado.")

	if _expand_button == null:
		push_error("Minimapa: BtnTelaCheia não encontrado.")

	_controls.mouse_filter = Control.MOUSE_FILTER_PASS

	# Coloca os botões por cima do mapa e da moldura.
	# Isso não muda seus anchors, offsets nem posição.
	move_child(_controls, get_child_count() - 1)

	if _zoom_in_button != null:
		var zoom_in_callable := Callable(self, "_zoom_in")

		if not _zoom_in_button.pressed.is_connected(
			zoom_in_callable
		):
			_zoom_in_button.pressed.connect(zoom_in_callable)


	if _zoom_out_button != null:
		var zoom_out_callable := Callable(self, "_zoom_out")

		if not _zoom_out_button.pressed.is_connected(
			zoom_out_callable
		):
			_zoom_out_button.pressed.connect(zoom_out_callable)


	if _expand_button != null:
		var overview_callable := Callable(
			self,
			"_toggle_exploration_view"
		)

		if not _expand_button.pressed.is_connected(
			overview_callable
		):
			_expand_button.pressed.connect(overview_callable)

		_expand_button.tooltip_text = "Mostrar visão geral da exploração"


# ============================================================
# POSIÇÃO FIXA DO MINIMAPA
# ============================================================

func _apply_compact_layout() -> void:
	# O painel permanece no canto superior direito.
	# A visão geral NÃO muda a posição nem o tamanho deste Control.
	set_anchors_preset(Control.PRESET_TOP_RIGHT)

	offset_left = -compact_panel_size.x - 16.0
	offset_top = 16.0
	offset_right = -16.0
	offset_bottom = 16.0 + compact_panel_size.y

	mouse_filter = Control.MOUSE_FILTER_IGNORE


# ============================================================
# ÁREA DO PAINEL
# ============================================================

func _panel_rect() -> Rect2:
	return Rect2(Vector2.ZERO, size)


func _effective_inset() -> Vector4:
	if frame_texture != null:
		return frame_content_inset

	return Vector4(8.0, 8.0, 8.0, 8.0)


# ============================================================
# ATUALIZAR ÁREA DO MAPA E MOLDURA
# ============================================================

func _layout_children() -> void:
	if (
		_map_clip == null
		or _map_canvas == null
		or _frame_overlay == null
	):
		return

	var panel := _panel_rect()
	var inset := _effective_inset()

	# O fundo ocupa apenas a abertura interna da moldura.
	# Os detalhes externos do PNG ficam sem o fundo escuro por trás.
	_frame_inner_background.position = panel.position + Vector2(
		inset.x,
		inset.y
	)

	_frame_inner_background.size = Vector2(
		maxf(1.0, panel.size.x - inset.x - inset.z),
		maxf(1.0, panel.size.y - inset.y - inset.w)
	)

	_frame_inner_background.color = PANEL_COLOR
	_frame_inner_background.visible = frame_texture != null



	# Na visão geral, o mapa usa uma área maior dentro da moldura.
	# O espaço reservado diminui, mas os botões permanecem imóveis.
	var header_space: float = 0.0
	var bottom_space: float = 0.0

	if not _overview_mode:
		if frame_texture != null:
			header_space = 24.0
			bottom_space = 12.0
		else:
			header_space = 33.0
			bottom_space = 14.0

	# Área interna de desenho, limitada pela moldura.
	_map_clip.position = panel.position + Vector2(
		inset.x,
		inset.y + header_space
	)

	_map_clip.size = Vector2(
		maxf(
			1.0,
			panel.size.x - inset.x - inset.z
		),
		maxf(
			1.0,
			panel.size.y - inset.y - inset.w
			- header_space - bottom_space
		)
	)

	_map_canvas.position = Vector2.ZERO
	_map_canvas.size = _map_clip.size

	# A imagem cobre o painel, mas sua proporção é preservada.
	_frame_overlay.position = panel.position
	_frame_overlay.size = panel.size
	_frame_overlay.texture = frame_texture
	_frame_overlay.visible = frame_texture != null

	# Não alteramos a posição do nó Botoes nem de seus filhos.
	queue_redraw()
	_map_canvas.queue_redraw()


# ============================================================
# BOTÃO: VISÃO GERAL DA EXPLORAÇÃO
# ============================================================

func _toggle_exploration_view() -> void:
	if not _overview_mode:
		# Guarda o zoom de acompanhamento do jogador.
		_zoom_before_overview = _zoom_level

		# Ativa a visão geral usando o espaço máximo da moldura.
		_overview_mode = true
		_zoom_level = 1.0

	else:
		# Volta ao acompanhamento da sala atual.
		_overview_mode = false
		_zoom_level = _zoom_before_overview

	_layout_children()
	_request_map_redraw()

	if _expand_button != null:
		_expand_button.tooltip_text = (
			"Voltar para a sala atual"
			if _overview_mode
			else "Mostrar visão geral da exploração"
		)


# ============================================================
# ZOOM
# ============================================================

func _zoom_in() -> void:
	if _overview_mode:
		_overview_mode = false
		_zoom_level = _zoom_before_overview
		_layout_children()

	_zoom_level = minf(
		max_zoom,
		_zoom_level * (1.0 + zoom_step)
	)

	_request_map_redraw()

	if _expand_button != null:
		_expand_button.tooltip_text = "Mostrar visão geral da exploração"


func _zoom_out() -> void:
	if _overview_mode:
		_overview_mode = false
		_zoom_level = _zoom_before_overview
		_layout_children()

	_zoom_level = maxf(
		min_zoom,
		_zoom_level / (1.0 + zoom_step)
	)

	_request_map_redraw()

	if _expand_button != null:
		_expand_button.tooltip_text = "Mostrar visão geral da exploração"


# ============================================================
# SOLICITAR REDESENHO
# ============================================================

func _request_map_redraw() -> void:
	if _map_canvas != null:
		_map_canvas.queue_redraw()

	queue_redraw()


# ============================================================
# DESENHAR O MAPA PROCEDURAL
# ============================================================

func _draw_map_content(canvas: Control) -> void:
	if (
		generator == null
		or generator.map.is_empty()
		or _room_positions.is_empty()
	):
		canvas.draw_string(
			ThemeDB.fallback_font,
			Vector2(8.0, 20.0),
			"...",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			11,
			MUTED_COLOR
		)

		return

	var visible_ids := _collect_visible_ids()

	if visible_ids.is_empty():
		canvas.draw_string(
			ThemeDB.fallback_font,
			Vector2(8.0, 20.0),
			"Explore para revelar o mapa",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			11,
			MUTED_COLOR
		)

		return


	# ========================================================
	# LIMITES ESPACIAIS DE TODAS AS SALAS
	# ========================================================
	# Esses limites são usados inclusive na visão geral.
	# Portanto, salas desconhecidas continuam ocupando seu
	# espaço lógico, mesmo que seus sprites não sejam desenhados.
	# ========================================================

	var min_x := 2147483647
	var min_y := 2147483647
	var max_x := -2147483647
	var max_y := -2147483647

	for position_value in _room_positions.values():
		var grid_pos: Vector2i = position_value

		min_x = mini(min_x, grid_pos.x)
		min_y = mini(min_y, grid_pos.y)

		max_x = maxi(max_x, grid_pos.x)
		max_y = maxi(max_y, grid_pos.y)

	if min_x == 2147483647:
		return

	var columns := maxi(1, max_x - min_x + 1)
	var rows := maxi(1, max_y - min_y + 1)


	# ========================================================
	# ESCALA DO MAPA
	# ========================================================

	var max_room_scale := maxf(
		large_room_scale,
		boss_room_scale
	)

	var base_step := (
		room_size * max_room_scale + room_gap
	)

	var scale_x: float
	var scale_y: float
	var fit_scale: float

	if _overview_mode:
		# VISÃO GERAL:
		# Usa a extensão de todas as salas geradas,
		# mesmo que algumas ainda não tenham sido descobertas.
		scale_x = canvas.size.x / (
			float(columns) * base_step.x
		)

		scale_y = canvas.size.y / (
			float(rows) * base_step.y
		)

		fit_scale = minf(scale_x, scale_y)

	else:
		# MODO NORMAL:
		# Aproxima as salas para destacar a sala atual.
		# normal_view_room_count controla quantas salas
		# cabem aproximadamente na área do minimapa.
		scale_x = canvas.size.x / (
			normal_view_room_count * base_step.x
		)

		scale_y = canvas.size.y / (
			normal_view_room_count * base_step.y
		)

		fit_scale = minf(scale_x, scale_y)

	var map_scale := clampf(
		fit_scale * _zoom_level,
		0.02,
		8.0
	)

	var step := base_step * map_scale
	var tile_size := room_size * map_scale


	# ========================================================
	# CENTRALIZAÇÃO
	# ========================================================

	var grid_center := Vector2(
		(float(min_x) + float(max_x)) * 0.5,
		(float(min_y) + float(max_y)) * 0.5
	)

	var anchor_grid_pos := grid_center

	if not _overview_mode:
		# Modo normal: a sala do jogador fica no centro.
		if (
			_current_room_id >= 0
			and _room_positions.has(_current_room_id)
		):
			var current_grid: Vector2i = (
				_room_positions[_current_room_id]
			)

			anchor_grid_pos = Vector2(current_grid)

	# Visão geral: anchor_grid_pos permanece no centro
	# espacial de TODAS as salas geradas.
	var area_center := canvas.size * 0.5

	var centers: Dictionary = {}

	for key in visible_ids.keys():
		var room_id := int(key)

		if not _room_positions.has(room_id):
			continue

		var grid_pos: Vector2i = _room_positions[room_id]

		centers[room_id] = area_center + (
			Vector2(grid_pos) - anchor_grid_pos
		) * step


	# ========================================================
	# CONEXÕES ENTRE SALAS DESCOBERTAS
	# ========================================================

	for key in visible_ids.keys():
		var room_id := int(key)

		if not centers.has(room_id):
			continue

		if not generator.map.has(room_id):
			continue

		var entry: Dictionary = generator.map[room_id]
		var links: Dictionary = entry.get("links", {})

		for link_value in links.values():
			var link: Dictionary = link_value
			var neighbor_id := int(link.get("id", -1))

			if neighbor_id <= room_id:
				continue

			# Nunca desenha uma conexão para uma sala
			# que ainda não está visível.
			if not visible_ids.has(neighbor_id):
				continue

			if not centers.has(neighbor_id):
				continue

			canvas.draw_line(
				centers[room_id],
				centers[neighbor_id],
				Color(0.53, 0.57, 0.63, 0.72),
				clampf(2.0 * map_scale, 1.0, 5.0),
				true
			)


	# ========================================================
	# SALAS DESCOBERTAS E ADJACENTES
	# ========================================================

	for key in visible_ids.keys():
		var room_id := int(key)

		if not centers.has(room_id):
			continue

		if not generator.map.has(room_id):
			continue

		var entry: Dictionary = generator.map[room_id]
		var generated_type := str(
			entry.get("type", "room")
		).to_lower()

		var room_type := _room_category(generated_type)

		var room_scale := _room_visual_scale(
			generated_type
		)

		var visual_tile_size := tile_size * room_scale
		var tint := _room_color(room_type)

		var visited := _visited_ids.has(room_id)
		var is_current := room_id == _current_room_id

		# Salas adjacentes ainda não visitadas ficam mais transparentes.
		var alpha := 1.0 if visited else 0.48

		var fill := Color(
			tint.r,
			tint.g,
			tint.b,
			alpha
		)

		var outline := (
			tint
			if visited
			else Color(tint.r, tint.g, tint.b, 0.8)
		)

		var rect := Rect2(
			centers[room_id] - visual_tile_size * 0.5,
			visual_tile_size
		)

		var room_texture := _room_texture(generated_type)

		if room_texture != null:
			# Desenha somente o sprite.
			# As partes transparentes deixam aparecer o fundo escuro,
			# sem o preenchimento verde por baixo.
			canvas.draw_texture_rect(
				room_texture,
				rect,
				false,
				Color(1.0, 1.0, 1.0, alpha)
			)

			# Apenas a sala atual recebe a borda vermelha.
			if is_current:
				_draw_cornerless_border(
					canvas,
					rect,
					Color("#ff0011"),
					2.5
				)

		else:
			# Alternativa caso a categoria não tenha um sprite configurado.
			canvas.draw_rect(rect, fill, true)

			if is_current:
				_draw_cornerless_border(
					canvas,
					rect,
					Color("#ff0011"),
					2.5
				)
			else:
				canvas.draw_rect(
					rect,
					outline,
					false,
					1.0
				)

		var border_width: float = 2.5 if is_current else 1.0
		var symbol := _room_symbol(room_type)

		var should_draw_symbol := (
			room_texture == null
			or draw_symbol_over_sprite
		)

		if (
			should_draw_symbol
			and symbol != ""
			and visual_tile_size.x >= 8.0
			and visual_tile_size.y >= 8.0
		):
			var font_size := clampi(
				int(round(visual_tile_size.y * 0.63)),
				8,
				14
			)

			var text_width := visual_tile_size.x + 4.0

			canvas.draw_string(
				ThemeDB.fallback_font,
				Vector2(
					centers[room_id].x - text_width * 0.5,
					centers[room_id].y
					+ float(font_size) * 0.34
				),
				symbol,
				HORIZONTAL_ALIGNMENT_CENTER,
				text_width,
				font_size,
				TEXT_COLOR
			)
# ============================================================
# BORDA DA SALA ATUAL COM CANTOS ABERTOS
# ============================================================

func _draw_cornerless_border(
	canvas: Control,
	rect: Rect2,
	color: Color,
	width: float = 2.5
	) -> void:
	var x := rect.position.x
	var y := rect.position.y
	var right := rect.position.x + rect.size.x
	var bottom := rect.position.y + rect.size.y

	# Tamanho das aberturas nos quatro cantos.
	var corner_gap := minf(
		minf(rect.size.x, rect.size.y) * 0.18,
		8.0
	)

	# Borda superior, com espaço nos dois cantos.
	canvas.draw_line(
		Vector2(x + corner_gap, y),
		Vector2(right - corner_gap, y),
		color,
		width,
		true
	)

	# Borda inferior.
	canvas.draw_line(
		Vector2(x + corner_gap, bottom),
		Vector2(right - corner_gap, bottom),
		color,
		width,
		true
	)

	# Borda esquerda.
	canvas.draw_line(
		Vector2(x, y + corner_gap),
		Vector2(x, bottom - corner_gap),
		color,
		width,
		true
	)

	# Borda direita.
	canvas.draw_line(
		Vector2(right, y + corner_gap),
		Vector2(right, bottom - corner_gap),
		color,
		width,
		true
	)


# ============================================================
# CATEGORIA VISUAL DA SALA
# ============================================================

func _room_category(generated_type: String) -> String:
	match generated_type:
		"start":
			return "start"

		"main":
			return "main"

		"boss":
			return "boss"

		_:
			# Corredores, ramificações e salas terminais.
			return "corridor"


# ============================================================
# TAMANHO VISUAL DA SALA
# ============================================================

func _room_visual_scale(generated_type: String) -> float:
	match generated_type:
		"main":
			return large_room_scale

		"boss":
			return boss_room_scale

		_:
			return 1.0


# ============================================================
# ESCOLHER SPRITE DA SALA
# ============================================================

func _room_texture(generated_type: String) -> Texture2D:
	match generated_type:
		"start":
			return sprite_start

		"main":
			return sprite_large_room

		"boss":
			return sprite_boss

		_:
			return sprite_corridor


# ============================================================
# CORES DAS QUATRO CATEGORIAS
# ============================================================

func _room_color(room_type: String) -> Color:
	match room_type:
		"start":
			return Color(0.19, 0.57, 0.43, 1.0)

		"boss":
			return Color(0.70, 0.22, 0.27, 1.0)

		"main":
			return Color(0.35, 0.39, 0.45, 1.0)

		_:
			return Color(0.28, 0.31, 0.36, 1.0)


# ============================================================
# SÍMBOLOS DAS QUATRO CATEGORIAS
# ============================================================

func _room_symbol(room_type: String) -> String:
	match room_type:
		"start":
			return "S"

		"boss":
			return "B"

		_:
			return ""
