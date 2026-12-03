extends HSlider

@onready var percent_label: Label = get_node_or_null("../Percent") as Label


func _ready() -> void:
	_on_setting_changed(AudioManager.get_metronome_volume())
	value_changed.connect(_on_value_changed)
	AudioManager.metronome_volume_changed.connect(_on_setting_changed)


func _on_value_changed(level: float) -> void:
	AudioManager.set_metronome_volume(level)


func _on_setting_changed(level: float) -> void:
	set_value_no_signal(level)
