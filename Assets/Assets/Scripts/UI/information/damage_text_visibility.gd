extends Node

# Este componente pertence ao Control raiz da cena DamageText.
@onready var damage_root: Control = get_parent() as Control


func _ready() -> void:
	SettingsManager.show_damage_numbers_changed.connect(_apply_visibility)
	damage_root.visibility_changed.connect(_on_visibility_changed)
	_apply_visibility(SettingsManager.show_damage_numbers)


func _apply_visibility(enabled: bool) -> void:
	damage_root.visible = enabled


func _on_visibility_changed() -> void:
	# Mantém a opção respeitada caso a animação tente mostrar o Control.
	if damage_root.visible and not SettingsManager.show_damage_numbers:
		damage_root.hide()
