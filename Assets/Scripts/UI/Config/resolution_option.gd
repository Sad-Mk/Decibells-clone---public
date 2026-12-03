extends OptionButton

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(3840, 2160),
	Vector2i(2560, 1440),
	Vector2i(1920, 1080),
	Vector2i(1600, 900),
	Vector2i(1440, 900),
	Vector2i(1366, 768),
	Vector2i(1280, 720),
	Vector2i(1024, 600),
	Vector2i(800, 600)
]

# Array auxiliar para armazenar apenas as resoluções permitidas para o monitor atual
var available_resolutions: Array[Vector2i] = []

func _ready() -> void:
	_populate_resolutions()
	item_selected.connect(_on_resolution_selected)

func _populate_resolutions() -> void:
	clear()
	available_resolutions.clear()
	
	var current_screen_idx = DisplayServer.window_get_current_screen()
	var screen_size: Vector2i = DisplayServer.screen_get_size(current_screen_idx)
	
	# Filtra apenas as resoluções que o monitor suporta (menores ou iguais à tela)
	for res in RESOLUTIONS:
		if res.x <= screen_size.x and res.y <= screen_size.y:
			available_resolutions.append(res)

	# Se a tela for menor que a menor resolução da lista, adiciona pelo menos a menor como fallback
	if available_resolutions.is_empty():
		available_resolutions.append(RESOLUTIONS.back())

	# O primeiro item do array filtrado (índice 0) é a maior resolução suportada pelo monitor
	var recommended_index: int = 0

	for i in range(available_resolutions.size()):
		var res = available_resolutions[i]
		var text_formatted = "Resolução: " + str(res.x) + " x " + str(res.y)
		
		if i == recommended_index:
			text_formatted += " (Recomendado)"
			
		add_item(text_formatted)

	# Seleciona a resolução atual da janela ou a recomendada por padrão
	var current_window_size: Vector2i = DisplayServer.window_get_size()
	var current_index: int = available_resolutions.find(current_window_size)

	if current_index != -1:
		select(current_index)
	else:
		select(recommended_index)

func _on_resolution_selected(index: int) -> void:
	# Usa o array filtrado para pegar a resolução correta
	var selected_res = available_resolutions[index]
	
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(selected_res)
	
	# Centraliza a janela na tela ativa
	var screen_idx = DisplayServer.window_get_current_screen()
	var screen_pos = DisplayServer.screen_get_position(screen_idx)
	var screen_size = DisplayServer.screen_get_size(screen_idx)
	
	var screen_center = screen_pos + (screen_size / 2)
	var window_position = screen_center - (selected_res / 2)
	DisplayServer.window_set_position(window_position)
