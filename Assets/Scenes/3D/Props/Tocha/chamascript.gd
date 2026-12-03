extends Node3D

@onready var luz: OmniLight3D = $OmniLight3D

var tempo := 0.0
var energia_base := 10.0

func _ready() -> void:
	luz.light_energy = energia_base

func definir_ativa(ativa: bool) -> void:
	set_process(ativa)

func _process(delta: float) -> void:
	tempo += delta

	var variacao := sin(tempo * 8.0) * 0.12
	variacao += sin(tempo * 13.7) * 0.06

	luz.light_energy = energia_base + variacao
