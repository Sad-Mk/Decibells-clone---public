extends OptionButton


func _ready() -> void:
	get_popup().add_theme_font_override("font", get_theme_font("font"))
	get_popup().add_theme_font_size_override("font_size", get_theme_font_size("font_size"))
	_on_setting_changed(AudioManager.get_rhythm_feedback_mode())
	item_selected.connect(_on_item_selected)
	AudioManager.rhythm_feedback_mode_changed.connect(_on_setting_changed)


func _on_item_selected(index: int) -> void:
	AudioManager.set_rhythm_feedback_mode(get_item_id(index))


func _on_setting_changed(mode: int) -> void:
	select(get_item_index(mode))
