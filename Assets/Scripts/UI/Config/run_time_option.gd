extends CheckButton


func _ready() -> void:
	set_pressed_no_signal(SettingsManager.show_run_time)
	toggled.connect(_on_toggled)
	SettingsManager.show_run_time_changed.connect(_on_setting_changed)


func _on_toggled(enabled: bool) -> void:
	SettingsManager.set_show_run_time(enabled)


func _on_setting_changed(enabled: bool) -> void:
	set_pressed_no_signal(enabled)
