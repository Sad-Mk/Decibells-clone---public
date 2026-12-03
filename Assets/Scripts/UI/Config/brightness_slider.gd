extends HSlider

func _ready() -> void:
	# Carrega a posição atual da barra com o valor salvo no Autoload
	value = SettingsManager.brightness
	
	# Conecta o sinal de alteração
	value_changed.connect(_on_brightness_value_changed)

func _on_brightness_value_changed(new_value: float) -> void:
	# Atualiza o brilho globalmente no jogo através do Autoload
	SettingsManager.set_brightness(new_value)
