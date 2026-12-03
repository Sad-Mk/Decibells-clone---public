extends Node

# Preserva os nomes publicos das texturas do script original.
# gdlint: disable=class-variable-name,class-load-variable-name

# Autoload: reconhece UI, pausa, instrumento equipado e ataques confirmados.
# Grupos opcionais em paineis VISUAIS: cursor_menu e cursor_waiting.

const GROUP_MENU: StringName = &"cursor_menu"
const GROUP_WAITING: StringName = &"cursor_waiting"
const PLAYER_GROUPS: Array[StringName] = [
	&"Player3d", &"audio_player", &"Player",
]

@export_category("Animacoes do cursor")
@export_range(0.02, 1.0, 0.01) var tempo_frame: float = 0.12
# Mantem o ataque perceptivel mesmo quando comeca e termina no mesmo frame.
@export_range(0.02, 1.0, 0.01) var tempo_ataque_minimo: float = 0.12

@export_category("Ponto de clique nas texturas")
# ZERO conserva o ponto de clique do CursorManager original.
@export var hotspot_menu: Vector2 = Vector2.ZERO
@export var hotspot_combate: Vector2 = Vector2.ZERO

var cursor_trompete: Array[Texture2D] = [
	preload("res://Assets/UI/CustomCursor/CombatCursors/trumpetIdle.png"),
	preload("res://Assets/UI/CustomCursor/CombatCursors/trumpetAttacking.png"),
]
var cursor_tambourine: Array[Texture2D] = [
	preload("res://Assets/UI/CustomCursor/CombatCursors/tambourineIdle.png"),
	preload("res://Assets/UI/CustomCursor/CombatCursors/tambourineAttacking.png"),
]
var cursor_violin: Array[Texture2D] = [
	preload("res://Assets/UI/CustomCursor/CombatCursors/violinIdle.png"),
	preload("res://Assets/UI/CustomCursor/CombatCursors/violinAttacking.png"),
]
var cursor_Menu: Texture2D = preload(
	"res://Assets/UI/CustomCursor/MenuCursors/cursorNormal.png"
)
var cursor_Sliders: Array[Texture2D] = [
	preload("res://Assets/UI/CustomCursor/MenuCursors/cursorSliders.png"),
	preload("res://Assets/UI/CustomCursor/MenuCursors/cursorSliders2.png"),
]
var cursor_OptBtn: Array[Texture2D] = [
	preload("res://Assets/UI/CustomCursor/MenuCursors/cursorOpBtn1.png"),
	preload("res://Assets/UI/CustomCursor/MenuCursors/cursorOpBtn2.png"),
	preload("res://Assets/UI/CustomCursor/MenuCursors/cursorOpBtn3.png"),
]
var cursor_Waiting: Array[Texture2D] = [
	preload("res://Assets/UI/CustomCursor/MenuCursors/cursorWaiting1.png"),
	preload("res://Assets/UI/CustomCursor/MenuCursors/cursorWaiting2.png"),
	preload("res://Assets/UI/CustomCursor/MenuCursors/cursorWaiting3.png"),
]

var cursor_combate_atual: Array[Texture2D] = []
var cursor_atual: Array[Texture2D] = []
var frame_atual: int = 0
var tempo: float = 0.0
var cursor_animado: bool = false
# Pode ser consultado no Remote Inspector para conferir a deteccao.
var estado_atual: StringName = &""

var _player: Node
var _player_tem_atacando: bool = false
var _player_tem_morto: bool = false
var _arma_atual: String = ""
var _ataque_por_sinal: bool = false
var _tempo_ataque: float = 0.0
var _slider_arrastado: Slider
var _popup_ids: Array[int] = []
var _espera_ids: Array[int] = []
var _hotspot_atual: Vector2 = Vector2.ZERO
var _ultima_textura: Texture2D
var _ultimo_hotspot: Vector2 = Vector2(-1.0, -1.0)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	get_tree().node_added.connect(_on_node_added)
	get_tree().node_removed.connect(_on_node_removed)
	_scan_tree.call_deferred(get_tree().root)
	_atualizar_contexto()


func _process(delta: float) -> void:
	_tempo_ataque = maxf(0.0, _tempo_ataque - delta)
	_atualizar_contexto()
	_avancar_animacao(delta)


func _on_node_added(node: Node) -> void:
	# Conecta o player antes do _ready para nao perder seus primeiros eventos.
	_tentar_registrar_player(node)
	_registrar_por_id.call_deferred(node.get_instance_id())


func _on_node_removed(node: Node) -> void:
	if node == _player:
		_player = null
		_ataque_por_sinal = false
		_tempo_ataque = 0.0
	if node == _slider_arrastado:
		_slider_arrastado = null


func _registrar_por_id(instance_id: int) -> void:
	var node := instance_from_id(instance_id) as Node
	if is_instance_valid(node) and node.is_inside_tree():
		_registrar_node(node)


func _scan_tree(node: Node) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	_registrar_node(node)
	for child in node.get_children(true):
		_scan_tree(child)


func _registrar_node(node: Node) -> void:
	if node == self or is_ancestor_of(node):
		return
	if node is Slider:
		var slider := node as Slider
		_conectar_uma_vez(slider, &"drag_started", _on_slider_drag_started.bind(slider))
		_conectar_uma_vez(slider, &"drag_ended", _on_slider_drag_ended.bind(slider))
	if node is OptionButton:
		_registrar_popup((node as OptionButton).get_popup())
	elif node is PopupMenu:
		_registrar_popup(node as PopupMenu)
	_tentar_registrar_player(node)


func _registrar_popup(popup: PopupMenu) -> void:
	var instance_id: int = popup.get_instance_id()
	if not _popup_ids.has(instance_id):
		_popup_ids.append(instance_id)


func _conectar_uma_vez(node: Node, sinal: StringName, callback: Callable) -> void:
	if node.has_signal(sinal) and not node.is_connected(sinal, callback):
		node.connect(sinal, callback)


func _tentar_registrar_player(node: Node) -> void:
	for grupo in PLAYER_GROUPS:
		if node.is_in_group(grupo):
			_registrar_player(node)
			return


func _registrar_player(node: Node) -> void:
	if is_instance_valid(_player) and _player.is_inside_tree() and _player != node:
		return
	if _player != node:
		_player = node
		_ataque_por_sinal = false
		_tempo_ataque = 0.0
		_player_tem_atacando = false
		_player_tem_morto = false
		for propriedade in node.get_property_list():
			if propriedade.name == &"atacando":
				_player_tem_atacando = true
			elif propriedade.name == &"morto":
				_player_tem_morto = true
	var instance_id: int = node.get_instance_id()
	_conectar_uma_vez(node, &"instrumento_trocado", _on_instrumento_trocado.bind(instance_id))
	_conectar_uma_vez(node, &"ataque_iniciado", _on_ataque_iniciado.bind(instance_id))
	_conectar_uma_vez(node, &"ataque_finalizado", _on_ataque_finalizado.bind(instance_id))


func _sincronizar_player() -> void:
	if is_instance_valid(_player) and _player.is_inside_tree():
		return
	_player = null
	_ataque_por_sinal = false
	_tempo_ataque = 0.0
	for grupo in PLAYER_GROUPS:
		var candidato: Node = get_tree().get_first_node_in_group(grupo)
		if candidato != null:
			_registrar_player(candidato)
			return


func _sincronizar_arma() -> void:
	# Tambem reconhece a arma restaurada de um save, sem depender de um clique.
	var global: Node = get_node_or_null("/root/Global")
	if global == null:
		return
	var dados: Variant = global.get("save_data")
	if not dados is Dictionary:
		return
	var armas: Variant = dados.get("weapons", {})
	if not armas is Dictionary:
		return
	var nome_arma: String = str(armas.get("ativa", ""))
	if nome_arma != _arma_atual:
		_definir_arma(nome_arma)


func _definir_arma(nome_arma: String) -> void:
	_arma_atual = nome_arma
	match nome_arma:
		"trompete":
			cursor_combate_atual = cursor_trompete
		"violino":
			cursor_combate_atual = cursor_violin
		"pandeiro":
			cursor_combate_atual = cursor_tambourine
		_:
			cursor_combate_atual = []


func _on_instrumento_trocado(instrumento: StringName, source_id: int) -> void:
	if _eh_player_atual(source_id):
		_definir_arma(String(instrumento))
		_atualizar_contexto()


func _on_ataque_iniciado(instrumento: StringName, source_id: int) -> void:
	if _eh_player_atual(source_id):
		_definir_arma(String(instrumento))
		cursor_ataque()


func _on_ataque_finalizado(source_id: int) -> void:
	if _eh_player_atual(source_id):
		cursor_idle()


func _eh_player_atual(source_id: int) -> bool:
	return is_instance_valid(_player) and _player.get_instance_id() == source_id


func _on_slider_drag_started(slider: Slider) -> void:
	_slider_arrastado = slider
	_atualizar_contexto()


func _on_slider_drag_ended(_mudou_valor: bool, slider: Slider) -> void:
	if _slider_arrastado == slider:
		_slider_arrastado = null
	_atualizar_contexto()


func _node_visivel(node: Node) -> bool:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return false
	# Grupos de menu/espera devem estar no painel ou CanvasLayer que e ocultado.
	if not (node is CanvasItem or node is CanvasLayer or node is Window):
		return false
	var atual: Node = node
	while atual != null:
		if atual is CanvasItem and not (atual as CanvasItem).is_visible_in_tree():
			return false
		if atual is CanvasLayer and not (atual as CanvasLayer).visible:
			return false
		if atual is Window and not (atual as Window).visible:
			return false
		atual = atual.get_parent()
	return true


func _grupo_visivel(grupo: StringName) -> bool:
	for node in get_tree().get_nodes_in_group(grupo):
		if _node_visivel(node):
			return true
	return false


func _tem_espera() -> bool:
	for indice in range(_espera_ids.size() - 1, -1, -1):
		var origem := instance_from_id(_espera_ids[indice]) as Node
		if not is_instance_valid(origem) or not origem.is_inside_tree():
			_espera_ids.remove_at(indice)
	return not _espera_ids.is_empty() or _grupo_visivel(GROUP_WAITING)


func _tem_popup_aberto() -> bool:
	var aberto: bool = false
	for indice in range(_popup_ids.size() - 1, -1, -1):
		var popup := instance_from_id(_popup_ids[indice]) as PopupMenu
		if not is_instance_valid(popup) or not popup.is_inside_tree():
			_popup_ids.remove_at(indice)
		elif popup.visible:
			aberto = true
	return aberto


func _controle_sob_mouse() -> Control:
	var atual: Node = get_viewport().gui_get_hovered_control()
	# Uma Label ou uma imagem pode ser o filho mais profundo sob o mouse.
	while atual != null and not atual is Viewport:
		if atual is Slider or atual is BaseButton:
			var controle := atual as Control
			if _node_visivel(controle) and controle.can_process():
				return controle
		atual = atual.get_parent()
	return null


func _em_menu() -> bool:
	if get_tree().paused or _grupo_visivel(GROUP_MENU):
		return true
	if not is_instance_valid(_player) or not _player.is_inside_tree():
		return true
	if not _player.can_process():
		return true
	return _player_tem_morto and bool(_player.get("morto"))


func _atualizar_contexto() -> void:
	_sincronizar_player()
	_sincronizar_arma()
	if _tem_espera():
		_exibir(&"espera", cursor_Waiting, true, hotspot_menu)
		return
	if _tem_popup_aberto():
		_exibir(&"option_aberto", cursor_OptBtn, true, hotspot_menu)
		return
	if is_instance_valid(_slider_arrastado):
		if (_node_visivel(_slider_arrastado) and _slider_arrastado.editable
				and _slider_arrastado.can_process()
				and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
			_exibir(&"slider_arrastando", cursor_Sliders, true, hotspot_menu)
			return
		_slider_arrastado = null
	var controle: Control = _controle_sob_mouse()
	if controle is Slider and (controle as Slider).editable:
		_exibir(&"slider_hover", cursor_Sliders, true, hotspot_menu)
		return
	if controle is OptionButton and not (controle as OptionButton).disabled:
		_exibir(&"option_hover", cursor_OptBtn, true, hotspot_menu)
		return
	if controle != null or _em_menu() or cursor_combate_atual.is_empty():
		_exibir(&"menu", [cursor_Menu], false, hotspot_menu)
		return
	var atacando: bool = _ataque_por_sinal or _tempo_ataque > 0.0
	if _player_tem_atacando:
		atacando = atacando or bool(_player.get("atacando"))
	if atacando and cursor_combate_atual.size() > 1:
		_exibir(&"combate_ataque", [cursor_combate_atual[1]], false, hotspot_combate)
	else:
		_exibir(&"combate_idle", [cursor_combate_atual[0]], false, hotspot_combate)


func _exibir(estado: StringName, frames: Array[Texture2D], animado: bool,
		ponto_clique: Vector2) -> void:
	if frames.is_empty():
		return
	if (estado_atual == estado and cursor_atual == frames
			and cursor_animado == (animado and frames.size() > 1)
			and _hotspot_atual == ponto_clique):
		return
	estado_atual = estado
	cursor_atual = frames
	cursor_animado = animado and frames.size() > 1
	_hotspot_atual = ponto_clique
	frame_atual = 0
	tempo = 0.0
	_aplicar_textura(cursor_atual[0])


func _avancar_animacao(delta: float) -> void:
	if not cursor_animado or cursor_atual.is_empty():
		return
	var intervalo: float = maxf(0.02, tempo_frame)
	tempo += delta
	if tempo < intervalo:
		return
	var passos: int = int(tempo / intervalo)
	tempo = fmod(tempo, intervalo)
	frame_atual = (frame_atual + passos) % cursor_atual.size()
	_aplicar_textura(cursor_atual[frame_atual])


func _aplicar_textura(textura: Texture2D) -> void:
	if textura == null:
		return
	var ponto: Vector2 = Vector2(
		clampf(_hotspot_atual.x, 0.0, float(textura.get_width() - 1)),
		clampf(_hotspot_atual.y, 0.0, float(textura.get_height() - 1))
	)
	if textura == _ultima_textura and ponto == _ultimo_hotspot:
		return
	_ultima_textura = textura
	_ultimo_hotspot = ponto
	# A Godot pode escolher HAND, HSIZE etc. ao passar por controles.
	# Registra a textura para cada forma para conservar o cursor personalizado.
	for forma in range(Input.CURSOR_HELP + 1):
		Input.set_custom_mouse_cursor(textura, forma, ponto)


func definir_espera(ativo: bool, origem: Node = null) -> void:
	# Use a cena/painel como origem para a espera terminar se ele for removido.
	if origem == null:
		origem = get_tree().current_scene
	if not is_instance_valid(origem):
		return
	var instance_id: int = origem.get_instance_id()
	if ativo and not _espera_ids.has(instance_id):
		_espera_ids.append(instance_id)
	elif not ativo:
		_espera_ids.erase(instance_id)
	_atualizar_contexto()


# Funcoes antigas continuam disponiveis. A prioridade da UI e preservada.
# Remova as chamadas antigas de hover: os controles agora sao reconhecidos.
func usar_cursor_animado(frames: Array[Texture2D]) -> void:
	if frames == cursor_Waiting:
		definir_espera(true)
	else:
		_atualizar_contexto()


func usar_cursor_menu() -> void:
	definir_espera(false)
	_atualizar_contexto()


func usar_cursor_combate(arma: Array[Texture2D]) -> void:
	if arma == cursor_trompete:
		_definir_arma("trompete")
	elif arma == cursor_violin:
		_definir_arma("violino")
	elif arma == cursor_tambourine:
		_definir_arma("pandeiro")
	_atualizar_contexto()


func atualizar_cursor_arma(nome_arma: String) -> void:
	_definir_arma(nome_arma)
	_atualizar_contexto()


func cursor_ataque() -> void:
	_ataque_por_sinal = true
	_tempo_ataque = maxf(0.02, tempo_ataque_minimo)
	_atualizar_contexto()


func cursor_idle() -> void:
	_ataque_por_sinal = false
	_atualizar_contexto()
