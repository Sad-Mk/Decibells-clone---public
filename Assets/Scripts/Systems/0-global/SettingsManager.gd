extends Node

signal show_damage_numbers_changed(enabled: bool)
signal show_run_time_changed(enabled: bool)
signal toggle_sprint_changed(enabled: bool)
signal highlight_unexplored_doors_changed(enabled: bool)
signal auto_aim_changed(enabled: bool)
signal show_start_tutorial_changed(enabled: bool)

const HUD_SETTINGS_PATH := "user://hud_settings.cfg"

# Guarda o valor atual do brilho na memória do jogo.
var brightness: float = 1.0
# Define se a corrida funciona por alternância.
var toggle_sprint := false
# Controla a exibição dos números de dano causado.
var show_damage_numbers: bool = true
# Controla a exibição do tempo da partida no HUD.
var show_run_time: bool = true

# Preferências globais de acessibilidade (independentes da partida).
var highlight_unexplored_doors: bool = true
var auto_aim: bool = false
var show_start_tutorial: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_hud_settings()
	_capture_default_bindings()
	_load_input_bindings()
	_configure_ui_actions()
	get_tree().node_added.connect(_on_node_added)
	get_tree().scene_changed.connect(_on_scene_changed)


func _on_node_added(node: Node) -> void:
	if node is WorldEnvironment:
		apply_brightness_to_node(node)


func apply_brightness_to_node(world_env: WorldEnvironment) -> void:
	if world_env and world_env.environment:
		world_env.environment.adjustment_enabled = true
		world_env.environment.adjustment_brightness = brightness


func set_brightness(value: float) -> void:
	brightness = value
	var current_env = get_tree().root.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if current_env:
		apply_brightness_to_node(current_env)


func set_show_damage_numbers(enabled: bool) -> void:
	if show_damage_numbers == enabled:
		return

	show_damage_numbers = enabled
	show_damage_numbers_changed.emit(enabled)
	_save_hud_settings()


func set_show_run_time(enabled: bool) -> void:
	if show_run_time == enabled:
		return

	show_run_time = enabled
	show_run_time_changed.emit(enabled)
	_save_hud_settings()


func set_toggle_sprint(enabled: bool) -> void:
	if toggle_sprint == enabled:
		return

	toggle_sprint = enabled
	toggle_sprint_changed.emit(enabled)
	_save_hud_settings()


func set_highlight_unexplored_doors(enabled: bool) -> void:
	if highlight_unexplored_doors == enabled:
		return
	highlight_unexplored_doors = enabled
	highlight_unexplored_doors_changed.emit(enabled)
	_save_hud_settings()


func set_auto_aim(enabled: bool) -> void:
	if auto_aim == enabled:
		return
	auto_aim = enabled
	auto_aim_changed.emit(enabled)
	_save_hud_settings()


func set_show_start_tutorial(enabled: bool) -> void:
	if show_start_tutorial == enabled:
		return
	show_start_tutorial = enabled
	show_start_tutorial_changed.emit(enabled)
	_save_hud_settings()


func _load_hud_settings() -> void:
	var config := ConfigFile.new()
	if config.load(HUD_SETTINGS_PATH) != OK:
		return

	show_damage_numbers = bool(config.get_value("hud", "show_damage_numbers", true))
	show_run_time = bool(config.get_value("hud", "show_run_time", true))
	toggle_sprint = bool(config.get_value("controls", "toggle_sprint", false))
	highlight_unexplored_doors = bool(config.get_value("accessibility", "highlight_unexplored_doors", true))
	auto_aim = bool(config.get_value("accessibility", "auto_aim", false))
	show_start_tutorial = bool(config.get_value("accessibility", "show_start_tutorial", true))


func _save_hud_settings() -> void:
	var config := ConfigFile.new()
	config.load(HUD_SETTINGS_PATH)
	config.set_value("hud", "show_damage_numbers", show_damage_numbers)
	config.set_value("hud", "show_run_time", show_run_time)
	config.set_value("controls", "toggle_sprint", toggle_sprint)
	config.set_value("accessibility", "highlight_unexplored_doors", highlight_unexplored_doors)
	config.set_value("accessibility", "auto_aim", auto_aim)
	config.set_value("accessibility", "show_start_tutorial", show_start_tutorial)
	var error := config.save(HUD_SETTINGS_PATH)
	if error != OK:
		push_warning("Não foi possível salvar as configurações. Erro: %s" % error)


# CONTROLES

const INPUT_SETTINGS_PATH := "user://input_bindings.cfg"
const KEYBOARD := 0
const CONTROLLER := 1
signal bindings_changed
signal input_device_changed(controller: bool)
var remapping_active := false
var using_controller := false
var _default_bindings: Dictionary = {}
var _axis_edges: Dictionary = {}

var input_actions = {
	"move_top": "Cima",
	"move_down": "Baixo",
	"move_left": "Esquerda",
	"move_right": "Direita",
	"run": "Correr",
	"dodge": "Esquivar",
	"interact": "Interagir",
	"change_weapon": "Trocar arma",
	"attack_unico": "Ataque",
	"pause": "Pausa"
}


func _capture_default_bindings() -> void:
	for action in input_actions:
		if InputMap.has_action(action):
			_default_bindings[action] = InputMap.action_get_events(action).duplicate(true)


func input_device(event: InputEvent) -> int:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return CONTROLLER
	if event is InputEventKey or event is InputEventMouseButton:
		return KEYBOARD
	return -1


func get_binding_count(action: String, device: int) -> int:
	return 2 if action == "attack_unico" and device == KEYBOARD else 1


func get_bindings(action: String, device: int) -> Array[InputEvent]:
	var result: Array[InputEvent] = []
	if InputMap.has_action(action):
		for event in InputMap.action_get_events(action):
			if input_device(event) == device:
				result.append(event)
	return result


func get_binding(action: String, device: int, slot: int = 0) -> InputEvent:
	var events := get_bindings(action, device)
	return events[slot] if slot >= 0 and slot < events.size() else null


# Compatibilidade com as consultas existentes de teclado/mouse.
func get_key_event(action_name: String) -> InputEvent:
	return get_binding(action_name, KEYBOARD)


func get_key_event_slot(action_name: String, slot: int) -> InputEvent:
	return get_binding(action_name, KEYBOARD, slot)


func _encode_binding(event: InputEvent) -> Dictionary:
	if event is InputEventKey:
		var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		return {"type": "key", "code": code}
	if event is InputEventMouseButton:
		return {"type": "mouse", "button": event.button_index}
	if event is InputEventJoypadButton:
		return {"type": "joy_button", "button": event.button_index}
	if event is InputEventJoypadMotion:
		return {"type": "joy_axis", "axis": event.axis, "direction": 1.0 if event.axis_value > 0 else -1.0}
	return {}


func _decode_binding(data: Variant) -> InputEvent:
	if not data is Dictionary:
		return null
	var event: InputEvent
	match str(data.get("type", "")):
		"key":
			var code := int(data.get("code", 0))
			if code <= 0:
				return null
			event = InputEventKey.new()
			event.physical_keycode = code
		"mouse":
			var button := int(data.get("button", 0))
			if button < 1 or button > 9:
				return null
			event = InputEventMouseButton.new()
			event.button_index = button
		"joy_button":
			var button := int(data.get("button", -1))
			if button < 0 or button >= JOY_BUTTON_MAX or button == JOY_BUTTON_BACK:
				return null
			event = InputEventJoypadButton.new()
			event.button_index = button
		"joy_axis":
			var axis := int(data.get("axis", -1))
			var direction := float(data.get("direction", 0.0))
			# O analógico direito continua reservado à mira manual.
			if axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
				return null
			if direction not in [-1.0, 1.0] or (axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] and direction < 0.0):
				return null
			event = InputEventJoypadMotion.new()
			event.axis = axis
			event.axis_value = direction
		_:
			return null
	event.device = -1
	return event


func _same_binding(a: InputEvent, b: InputEvent) -> bool:
	return _encode_binding(a) == _encode_binding(b)


func change_binding(action: String, device: int, slot: int, new_event: InputEvent) -> String:
	if not input_actions.has(action) or not InputMap.has_action(action):
		return "Ação inválida."
	if input_device(new_event) != device:
		return "Use o dispositivo escolhido."
	var event := _decode_binding(_encode_binding(new_event))
	if event == null:
		return "Entrada reservada ou inválida."
	if event is InputEventKey and event.physical_keycode == KEY_F11:
		return "F11 está reservado para tela cheia."
	var events := get_bindings(action, device)
	if slot < 0 or slot >= get_binding_count(action, device) or slot > events.size():
		return "Atalho inválido."

	for other in input_actions:
		var bindings := get_bindings(other, device)
		for index in range(bindings.size()):
			if other == action and index == slot:
				continue
			if _same_binding(bindings[index], event):
				return "Já atribuído a: " + input_actions[other]

	if slot == events.size():
		events.append(event)
	else:
		events[slot] = event
	_replace_device(action, device, events)
	_save_input_bindings()
	bindings_changed.emit()
	return ""


func _replace_device(action: String, device: int, replacements: Array[InputEvent]) -> void:
	# Evita manter uma ação pressionada se o atalho antigo for removido.
	Input.action_release(action)
	_axis_edges.clear()
	for event in InputMap.action_get_events(action):
		if input_device(event) == device:
			InputMap.action_erase_event(action, event)
	for event in replacements:
		InputMap.action_add_event(action, event)


func reset_bindings(device: int) -> void:
	for action in _default_bindings:
		var defaults: Array[InputEvent] = []
		for event in _default_bindings[action]:
			if input_device(event) == device:
				defaults.append(event)
		_replace_device(action, device, defaults)
	_save_input_bindings()
	bindings_changed.emit()


func _save_input_bindings() -> void:
	var config := ConfigFile.new()
	for action in _default_bindings:
		var encoded: Array = []
		for event in InputMap.action_get_events(action):
			encoded.append(_encode_binding(event))
		config.set_value("bindings", action, encoded)
	var error := config.save(INPUT_SETTINGS_PATH)
	if error != OK:
		push_warning("Não foi possível salvar os controles: %s" % error)


func _load_input_bindings() -> void:
	var config := ConfigFile.new()
	if config.load(INPUT_SETTINGS_PATH) != OK:
		return
	var profile: Dictionary = {}
	var seen: Array[InputEvent] = []
	for action in _default_bindings:
		var fallback: Array = []
		for event in _default_bindings[action]:
			fallback.append(_encode_binding(event))
		var encoded: Variant = config.get_value("bindings", action, fallback)
		if not encoded is Array:
			return
		var events: Array[InputEvent] = []
		var counts := [0, 0]
		for data in encoded:
			var event := _decode_binding(data)
			if event == null:
				return
			var device := input_device(event)
			counts[device] += 1
			if counts[device] > get_binding_count(action, device):
				return
			for previous in seen:
				if _same_binding(previous, event):
					return
			seen.append(event)
			events.append(event)
		if counts[KEYBOARD] != get_binding_count(action, KEYBOARD) or counts[CONTROLLER] != get_binding_count(action, CONTROLLER):
			return
		profile[action] = events
	# Só aplica depois de validar o perfil inteiro. Um arquivo incompleto
	# ou inválido nunca deixa o jogador sem controles.
	for action in profile:
		InputMap.action_erase_events(action)
		for event in profile[action]:
			InputMap.action_add_event(action, event)


func binding_label(event: InputEvent) -> String:
	if event == null:
		return "Nenhum"
	if event is InputEventKey:
		return event.as_text().replace(" - Physical", "").replace(" (Physical)", "")
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT: return "Mouse esquerdo"
			MOUSE_BUTTON_RIGHT: return "Mouse direito"
			MOUSE_BUTTON_MIDDLE: return "Mouse central"
		return "Mouse %d" % event.button_index
	if event is InputEventJoypadButton:
		var nomes := {
			JOY_BUTTON_A: "A / Cruz", JOY_BUTTON_B: "B / Círculo",
			JOY_BUTTON_X: "X / Quadrado", JOY_BUTTON_Y: "Y / Triângulo",
			JOY_BUTTON_LEFT_SHOULDER: "LB / L1", JOY_BUTTON_RIGHT_SHOULDER: "RB / R1",
			JOY_BUTTON_LEFT_STICK: "LS / L3", JOY_BUTTON_RIGHT_STICK: "RS / R3",
			JOY_BUTTON_START: "Start / Options", JOY_BUTTON_DPAD_UP: "Direcional ↑",
			JOY_BUTTON_DPAD_DOWN: "Direcional ↓", JOY_BUTTON_DPAD_LEFT: "Direcional ←",
			JOY_BUTTON_DPAD_RIGHT: "Direcional →"
		}
		return str(nomes.get(event.button_index, "Botão %d" % event.button_index))
	if event is InputEventJoypadMotion:
		match event.axis:
			JOY_AXIS_LEFT_X: return "Analógico E " + ("→" if event.axis_value > 0 else "←")
			JOY_AXIS_LEFT_Y: return "Analógico E " + ("↓" if event.axis_value > 0 else "↑")
			JOY_AXIS_TRIGGER_LEFT: return "LT / L2"
			JOY_AXIS_TRIGGER_RIGHT: return "RT / R2"
	return event.as_text()


func action_pressed_once(event: InputEvent, action: StringName) -> bool:
	if event is InputEventJoypadMotion:
		# Um gatilho gera vários eventos enquanto é pressionado. Detecta
		# apenas a passagem da zona morta para o estado pressionado.
		var valid_axis := false
		for binding in get_bindings(action, CONTROLLER):
			if binding is InputEventJoypadMotion and binding.axis == event.axis:
				valid_axis = true
				break
		if not valid_axis:
			return false
		var key := "%s:%d:%d" % [action, event.device, event.axis]
		var previous: Dictionary = _axis_edges.get(key, {})
		# Mais de um nó pode consultar o mesmo evento sem consumir a borda.
		var event_id := event.get_instance_id()
		if previous.get("event", 0) == event_id:
			return bool(previous.get("just_pressed", false))
		var pressed := event.is_action_pressed(action, false, true)
		var just_pressed := pressed and not bool(previous.get("pressed", false))
		_axis_edges[key] = {"event": event_id, "pressed": pressed, "just_pressed": just_pressed}
		return just_pressed
	return event.is_action_pressed(action)


# Navegação dos menus independente dos comandos de jogo.
func _configure_ui_actions() -> void:
	for row in [
		["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B],
		["ui_left", JOY_BUTTON_DPAD_LEFT], ["ui_right", JOY_BUTTON_DPAD_RIGHT],
		["ui_up", JOY_BUTTON_DPAD_UP], ["ui_down", JOY_BUTTON_DPAD_DOWN]
	]:
		var event := InputEventJoypadButton.new()
		event.device = -1
		event.button_index = row[1]
		if not InputMap.action_has_event(row[0], event):
			InputMap.action_add_event(row[0], event)
	for row in [
		["ui_left", JOY_AXIS_LEFT_X, -1.0], ["ui_right", JOY_AXIS_LEFT_X, 1.0],
		["ui_up", JOY_AXIS_LEFT_Y, -1.0], ["ui_down", JOY_AXIS_LEFT_Y, 1.0]
	]:
		var event := InputEventJoypadMotion.new()
		event.device = -1
		event.axis = row[1]
		event.axis_value = row[2]
		if not InputMap.action_has_event(row[0], event):
			InputMap.action_add_event(row[0], event)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion and not remapping_active:
		for action in input_actions:
			action_pressed_once(event, action)
	var joy: bool = (event is InputEventJoypadButton and event.pressed) or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.55)
	if joy:
		_set_using_controller(true)
		if not remapping_active:
			var scene := get_tree().current_scene
			if scene is Control and not is_instance_valid(get_viewport().gui_get_focus_owner()):
				if focus_first(scene):
					get_viewport().set_input_as_handled()
	elif (event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed) or (event is InputEventMouseMotion and event.relative.length_squared() > 1.0):
		_set_using_controller(false)


func _set_using_controller(enabled: bool) -> void:
	if using_controller != enabled:
		using_controller = enabled
		input_device_changed.emit(enabled)


func _on_scene_changed() -> void:
	if using_controller and get_tree().current_scene is Control:
		focus_first.call_deferred(get_tree().current_scene)


func _unhandled_input(event: InputEvent) -> void:
	if remapping_active or not event is InputEventJoypadButton or not event.is_action_pressed("ui_cancel"):
		return
	var scene := get_tree().current_scene
	if not scene is Control:
		return
	# B / Círculo retorna de telas de menu ou cancela uma confirmação aberta.
	for nome in ["cancelar", "voltar"]:
		for child in scene.find_children(nome, "Button", true, false):
			var button := child as Button
			if _visible_button(button):
				get_viewport().set_input_as_handled()
				button.pressed.emit()
				return


func focus_first(root: Node) -> bool:
	if not is_instance_valid(root) or not root.is_inside_tree():
		return false
	for child in root.find_children("*", "BaseButton", true, false):
		var button := child as BaseButton
		if _visible_button(button) and button.focus_mode != Control.FOCUS_NONE:
			button.grab_focus()
			return true
	return false


func _visible_button(button: BaseButton) -> bool:
	if button.disabled or not button.is_visible_in_tree():
		return false
	var parent := button.get_parent()
	while is_instance_valid(parent):
		if parent is CanvasLayer and not parent.visible:
			return false
		parent = parent.get_parent()
	return true
