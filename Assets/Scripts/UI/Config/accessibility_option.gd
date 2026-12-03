extends CheckButton

enum Option { HIGHLIGHT_DOORS, AUTO_AIM, START_TUTORIAL }

@export var option: Option = Option.HIGHLIGHT_DOORS


func _ready() -> void:
	match option:
		Option.HIGHLIGHT_DOORS:
			set_pressed_no_signal(SettingsManager.highlight_unexplored_doors)
			SettingsManager.highlight_unexplored_doors_changed.connect(set_pressed_no_signal)
		Option.AUTO_AIM:
			set_pressed_no_signal(SettingsManager.auto_aim)
			SettingsManager.auto_aim_changed.connect(set_pressed_no_signal)
		Option.START_TUTORIAL:
			set_pressed_no_signal(SettingsManager.show_start_tutorial)
			SettingsManager.show_start_tutorial_changed.connect(set_pressed_no_signal)
	toggled.connect(_on_toggled)


func _on_toggled(enabled: bool) -> void:
	match option:
		Option.HIGHLIGHT_DOORS:
			SettingsManager.set_highlight_unexplored_doors(enabled)
		Option.AUTO_AIM:
			SettingsManager.set_auto_aim(enabled)
		Option.START_TUTORIAL:
			SettingsManager.set_show_start_tutorial(enabled)
