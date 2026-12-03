extends OptionButton


func _ready() -> void:
	get_popup().add_theme_font_override("font", get_theme_font("font"))
	get_popup().add_theme_font_size_override("font_size", get_theme_font_size("font_size"))
	_on_setting_changed(SettingsManager.toggle_sprint)
	item_selected.connect(_on_item_selected)
	SettingsManager.toggle_sprint_changed.connect(_on_setting_changed)


func _on_item_selected(index: int) -> void:
	SettingsManager.set_toggle_sprint(get_item_id(index) == 1)


func _on_setting_changed(enabled: bool) -> void:
	select(get_item_index(1 if enabled else 0))
