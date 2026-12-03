extends Control

@onready var tempo_jogo: Label = $"Labels/txt-tempo-de-jogo/tempo-jogo"
@onready var kills: Label = $"Labels/txt-inimigos-abatidos/kills"

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	tempo_jogo.text = _formatar_tempo(Global.tempo_jogo)
	kills.text = str(int(Global.inimigos_mortos))

func _on_voltarmenu_pressed() -> void:
	get_tree().change_scene_to_file("res://Assets/Scenes/UI/Interface/Tela-inicial/initial_screen.tscn")

func _formatar_tempo(tempo: float) -> String:
	var minutos := int(tempo) / 60
	var segundos := int(tempo) % 60
	
	return "%02d:%02d" % [minutos, segundos]
