extends HSlider


func _ready() -> void:
	# 1. Carrega a posição atual do slider direto do Autoload ao abrir o menu
	value = AudioManager.get_weapons_volume()
	
	# 2. Conecta o sinal de alteração via código
	value_changed.connect(_on_value_changed)

func _on_value_changed(new_value: float) -> void:
	# 3. Envia o novo valor para o Autoload
	AudioManager.set_weapons_volume(new_value)
