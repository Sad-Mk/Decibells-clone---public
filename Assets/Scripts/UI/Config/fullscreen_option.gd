extends CheckButton # Ou CheckBox, dependendo do nó que você está usando

func _ready() -> void:
	# Verifica se o jogo já está em tela cheia ao iniciar
	var current_mode = DisplayServer.window_get_mode()
	var is_fullscreen = current_mode == DisplayServer.WINDOW_MODE_FULLSCREEN or current_mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	
	# Marca/desmarca o próprio botão sem emitir o sinal novamente
	set_pressed_no_signal(is_fullscreen)
	
	# Conecta o sinal do próprio botão
	toggled.connect(_on_fullscreen_toggled)

func _on_fullscreen_toggled(is_fullscreen: bool) -> void:
	if is_fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
