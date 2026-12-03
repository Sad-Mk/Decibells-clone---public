extends CheckButton


func _ready() -> void:
	set_pressed_no_signal(SettingsManager.show_damage_numbers)
	toggled.connect(_on_toggled)
	SettingsManager.show_damage_numbers_changed.connect(_on_setting_changed)


func _on_toggled(enabled: bool) -> void:
	SettingsManager.set_show_damage_numbers(enabled)


func _on_setting_changed(enabled: bool) -> void:
	set_pressed_no_signal(enabled)
