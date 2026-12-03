extends OptionButton


func _ready() -> void:
	add_item("Segurar para correr")
	add_item("Alternar corrida")

	select(0)

	item_selected.connect(_on_sprint_mode_selected)


func _on_sprint_mode_selected(index: int) -> void:
	if index == 0:
		SettingsManager.toggle_sprint = false
	else:
		SettingsManager.toggle_sprint = true
