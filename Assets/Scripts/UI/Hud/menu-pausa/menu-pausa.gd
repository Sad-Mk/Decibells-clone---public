extends Control


@onready var bg_pause_menu: Panel = $"bg-pause-menu"

@onready var menu_screen: CanvasLayer = $menu_screen
@onready var rhythm_system: CanvasLayer = $"../RhythmSystem"
@onready var life_and_breath: CanvasLayer = $"../LifeAndBreath"
@onready var economia_hud: CanvasLayer = $"../EconomiaHud"

@onready var minimap_ui: MinimapUI = $"../MinimapUI"
@onready var skills_cooldown: CanvasLayer = $"../SkillsCooldown"

@onready var configuracoes_menu: Control = $ConfiguracoesMenu


var is_paused := false


func _ready() -> void:
	# Este nó continua processando mesmo com a árvore pausada.
	process_mode = Node.PROCESS_MODE_ALWAYS
	
	menu_screen.visible = false
	bg_pause_menu.visible = false
	
	configuracoes_menu.visible = false


func _input(event: InputEvent) -> void:
	if LoadingScreen.loading_ativo or SettingsManager.remapping_active or get_tree().has_group(&"cutscene_touro_ativa"):
		return
	if get_tree().paused and not is_paused:
		return
	if is_paused and event.is_action_pressed("ui_cancel") and (event is InputEventJoypadButton or not event.is_action_pressed("pause")):
		if configuracoes_menu.visible:
			configuracoes_menu.fechar()
		else:
			_fechar_menu()
		get_viewport().set_input_as_handled()
		return
	if SettingsManager.action_pressed_once(event, &"pause"):
		if is_paused:
			_fechar_menu()
		else:
			_abrir_menu()
		get_viewport().set_input_as_handled()


func _abrir_menu() -> void:
	is_paused = true
	
	get_tree().paused = true
	
	menu_screen.visible = true
	bg_pause_menu.visible = true
	
	rhythm_system.visible = false
	life_and_breath.visible = false
	minimap_ui.visible = false
	skills_cooldown.visible = false
	economia_hud.visible = false
	menu_screen.get_node("TextureRect/buttons/resume").grab_focus()


func _fechar_menu() -> void:
	is_paused = false
	
	get_tree().paused = false
	
	menu_screen.visible = false
	bg_pause_menu.visible = false
	
	rhythm_system.visible = true
	life_and_breath.visible = true
	minimap_ui.visible = true
	skills_cooldown.visible = true
	economia_hud.visible = true
	configuracoes_menu.hide()


func _on_save_pressed() -> void:
	var slot_atual: int = Global.current_slot

	if slot_atual < 0:
		push_error("Não foi possível salvar: slot inválido.")
		return

	if SaveManager.salvar(slot_atual):
		print("Jogo salvo no slot ", slot_atual)
		print(
			"Seed salva: ",
			Global.save_data.get("run", {}).get("seed", 0)
		)
	else:
		push_error(
			"Não foi possível salvar o slot %d." % slot_atual
		)


func _on_resume_pressed() -> void:
	_fechar_menu()


func _on_quit_pressed() -> void:
	is_paused = false
	get_tree().paused = false
	
	get_tree().change_scene_to_file(
		"res://Assets/Scenes/UI/Interface/Tela-inicial/initial_screen.tscn"
	)


func _on_settings_pressed() -> void:
	configuracoes_menu.abrir()
