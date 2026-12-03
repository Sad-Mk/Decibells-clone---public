extends OptionButton

# Opções de limite de FPS (0 representa FPS Ilimitado / Desativado)
const FPS_LIMITS: Array[int] = [30, 60, 120, 144, 240, 0]

func _ready() -> void:
	_populate_fps_options()
	item_selected.connect(_on_fps_selected)

func _populate_fps_options() -> void:
	clear()
	
	for limit in FPS_LIMITS:
		var text_formatted = "Limite de quadros: "
		
		if limit == 0:
			text_formatted += "Ilimitado"
		else:
			text_formatted += str(limit) + " FPS"
			
		add_item(text_formatted)
	
	# Obtém o limite atual da Engine e seleciona a opção correspondente
	var current_fps_limit = Engine.max_fps
	var current_index = FPS_LIMITS.find(current_fps_limit)
	
	if current_index != -1:
		select(current_index)
	else:
		# Se estiver em 0 (padrão), seleciona a opção "Ilimitado"
		var unlimited_index = FPS_LIMITS.find(0)
		select(unlimited_index if unlimited_index != -1 else 0)

func _on_fps_selected(index: int) -> void:
	var selected_limit = FPS_LIMITS[index]
	Engine.max_fps = selected_limit
