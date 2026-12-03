extends VBoxContainer
## Painel compartilhado entre as configurações do menu e da pausa.

const FONT = preload("res://Assets/Fonts/KellySlab-Regular.ttf")
const CAPTURE_AXIS := 0.65
const RELEASE_AXIS := 0.30

var _device := SettingsManager.KEYBOARD
var _rows: GridContainer
var _keyboard_tab: Button
var _controller_tab: Button
var _status: Label
var _sprint: OptionButton
var _buttons: Dictionary = {}
var _capturing := false
var _action := ""
var _slot := 0
var _capture_button: Button
var _captured: InputEvent
var _armed_axes: Dictionary = {}


func _ready() -> void:
	add_theme_constant_override("separation", 4)
	var tabs := HBoxContainer.new()
	add_child(tabs)
	_keyboard_tab = _button("Teclado e mouse")
	_controller_tab = _button("Controle")
	var group := ButtonGroup.new()
	for tab in [_keyboard_tab, _controller_tab]:
		tab.toggle_mode = true
		tab.button_group = group
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(tab)
	_keyboard_tab.pressed.connect(_select_device.bind(SettingsManager.KEYBOARD))
	_controller_tab.pressed.connect(_select_device.bind(SettingsManager.CONTROLLER))

	_rows = GridContainer.new()
	_rows.columns = 2
	_rows.add_theme_constant_override("h_separation", 12)
	_rows.add_theme_constant_override("v_separation", 3)
	add_child(_rows)
	var sprint_row := HBoxContainer.new()
	add_child(sprint_row)
	var sprint_label := _label("Modo de corrida:")
	sprint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sprint_row.add_child(sprint_label)
	_sprint = OptionButton.new()
	_sprint.add_theme_font_override("font", FONT)
	_sprint.add_theme_font_size_override("font_size", 20)
	_sprint.add_item("Segurar para correr")
	_sprint.add_item("Alternar para correr")
	_sprint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sprint_row.add_child(_sprint)
	_sprint.item_selected.connect(_on_sprint_selected)
	SettingsManager.toggle_sprint_changed.connect(_sync_sprint)
	_sync_sprint(SettingsManager.toggle_sprint)

	var reset := _button("Restaurar padrões deste dispositivo")
	add_child(reset)
	reset.pressed.connect(_reset)
	_status = _label("")
	_status.add_theme_font_size_override("font_size", 17)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 42
	add_child(_status)
	SettingsManager.bindings_changed.connect(_refresh)
	visibility_changed.connect(_on_visibility_changed)
	_select_device(SettingsManager.CONTROLLER if SettingsManager.using_controller else SettingsManager.KEYBOARD)


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 20)
	button.custom_minimum_size.y = 29
	button.focus_mode = Control.FOCUS_ALL
	return button


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", 21)
	return label


func _select_device(device: int) -> void:
	_cancel_capture()
	_device = device
	_keyboard_tab.set_pressed_no_signal(device == SettingsManager.KEYBOARD)
	_controller_tab.set_pressed_no_signal(device == SettingsManager.CONTROLLER)
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_buttons.clear()

	for action in SettingsManager.input_actions:
		var label := _label(SettingsManager.input_actions[action])
		label.custom_minimum_size.x = 130
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_rows.add_child(label)
		var slots := HBoxContainer.new()
		slots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_rows.add_child(slots)
		var buttons: Array[Button] = []
		for slot in range(SettingsManager.get_binding_count(action, device)):
			var button := _button("")
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slots.add_child(button)
			button.pressed.connect(_begin_capture.bind(action, slot, button))
			buttons.append(button)
		_buttons[action] = buttons
	_refresh()
	_default_status()


func _refresh() -> void:
	for action in _buttons:
		var buttons: Array = _buttons[action]
		for slot in range(buttons.size()):
			var button := buttons[slot] as Button
			button.text = SettingsManager.binding_label(SettingsManager.get_binding(action, _device, slot))
	if _capturing and _captured == null and is_instance_valid(_capture_button):
		_capture_button.text = "Aguardando..."


func _default_status() -> void:
	if _device == SettingsManager.CONTROLLER:
		_status.text = "Analógico direito: mira manual. Back / Select cancela a troca."
	else:
		_status.text = "Selecione um atalho para trocar. Esc cancela a troca."


func _begin_capture(action: String, slot: int, button: Button) -> void:
	if _capturing or SettingsManager.remapping_active:
		return
	_capturing = true
	SettingsManager.remapping_active = true
	_action = action
	_slot = slot
	_capture_button = button
	_captured = null
	_armed_axes.clear()
	for device in Input.get_connected_joypads():
		for axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			_armed_axes[Vector2i(device, axis)] = absf(Input.get_joy_axis(device, axis)) < RELEASE_AXIS
	button.text = "Aguardando..."
	CursorManager.usar_cursor_animado(CursorManager.cursor_Waiting)
	_status.text = "Pressione um botão ou mova o analógico. Back / Select ou Esc cancela." if _device == SettingsManager.CONTROLLER else "Pressione uma tecla ou botão do mouse. Esc cancela."


func _input(event: InputEvent) -> void:
	if not _capturing:
		return
	# Enquanto aguarda, nenhum botão pode também navegar ou fechar a pausa.
	get_viewport().set_input_as_handled()
	if (event is InputEventKey and event.pressed and (event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE)) or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_BACK):
		_cancel_capture()
		return
	if _captured != null:
		if _released(event):
			_cancel_capture()
		return
	if SettingsManager.input_device(event) != _device:
		return
	if event is InputEventJoypadMotion:
		var key := Vector2i(event.device, event.axis)
		if absf(event.axis_value) < RELEASE_AXIS:
			_armed_axes[key] = true
			return
		if absf(event.axis_value) < CAPTURE_AXIS or not _armed_axes.get(key, true):
			return
		_armed_axes[key] = false
	elif not event.is_pressed() or event.is_echo():
		return
	var error := SettingsManager.change_binding(_action, _device, _slot, event)
	if not error.is_empty():
		_status.text = error + " Escolha outro comando."
		return
	_captured = event.duplicate()
	_refresh()
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		_cancel_capture()
	else:
		_status.text = "Solte o comando para concluir."


func _released(event: InputEvent) -> bool:
	if event is InputEventJoypadMotion and _captured is InputEventJoypadMotion:
		return event.device == _captured.device and event.axis == _captured.axis and absf(event.axis_value) < RELEASE_AXIS
	if event is InputEventJoypadButton and _captured is InputEventJoypadButton:
		return event.device == _captured.device and event.button_index == _captured.button_index and not event.pressed
	if event is InputEventKey and _captured is InputEventKey:
		return event.physical_keycode == _captured.physical_keycode and event.keycode == _captured.keycode and not event.pressed
	if event is InputEventMouseButton and _captured is InputEventMouseButton:
		return event.button_index == _captured.button_index and not event.pressed
	return false


func _cancel_capture() -> void:
	if not _capturing:
		return
	_capturing = false
	SettingsManager.remapping_active = false
	_captured = null
	_capture_button = null
	CursorManager.usar_cursor_menu()
	_refresh()
	_default_status()


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		_cancel_capture()


func _exit_tree() -> void:
	if _capturing:
		SettingsManager.remapping_active = false


func _reset() -> void:
	SettingsManager.reset_bindings(_device)
	_status.text = "Comandos padrão restaurados."


func _sync_sprint(enabled: bool) -> void:
	_sprint.select(1 if enabled else 0)


func _on_sprint_selected(index: int) -> void:
	SettingsManager.set_toggle_sprint(index == 1)
