extends Control

# Referência ao ColorRect branco de transição
@onready var flash_rect: ColorRect = $CanvasLayer/FlashRect

# Referência ao container onde estão os botões
@onready var container_botoes: VBoxContainer = %VBoxC_buttons

# Referência ao container onde está a logo
@onready var titulo_jogo: VBoxContainer = %VBoxC_logo

func _ready() -> void:
	Global.contando_tempo = false
	# MOUSE FILTER IGNORE: Impede que os ColorRects bloqueiem cliques de mouse no menu
	if flash_rect != null:
		flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flash_rect.visible = true
		flash_rect.modulate.a = 1.0
	
	# 1. Posiciona os elementos fora do lugar original
	preparar_elementos()
	
	# 2. Toca a transição de entrada do menu (Flash)
	tocar_efeito_flash()
	
	# 3. Anima a entrada da logo
	animar_entrada_titulo()
	
	# 4. Anima a entrada dos botões em cascata
	animar_entrada_botoes()

func preparar_elementos() -> void:
	# 1. Prepara os botões (Invisíveis e movidos para a esquerda)
	if container_botoes != null:
		for botao in container_botoes.get_children():
			if botao is Control:
				botao.modulate.a = 0.0
				botao.position.x -= 120.0
	else:
		printerr("Erro: 'container_botoes' não foi encontrado! Verifique a opção Unique Name (%).")

	# 2. Prepara o Título (Invisível e deslocado para a DIREITA)
	if titulo_jogo != null:
		titulo_jogo.modulate.a = 0.0
		titulo_jogo.position.x += 150.0  # Move 150px para a direita
	else:
		printerr("Erro: 'titulo_jogo' não foi encontrado! Verifique a opção Unique Name (%).")

func animar_entrada_titulo() -> void:
	if titulo_jogo == null:
		return
	var tween = create_tween().set_parallel(true)
	
	# Transparência (0 -> 1)
	tween.tween_property(titulo_jogo, "modulate:a", 1.0, 0.6)\
		.set_delay(0.2)\
		.set_trans(Tween.TRANS_CUBIC)\
		.set_ease(Tween.EASE_OUT)
	
	# Posição X: Subtrai exatamente os 150.0px para retornar à posição inicial
	tween.tween_property(titulo_jogo, "position:x", titulo_jogo.position.x - 150.0, 0.8)\
		.set_delay(0.2)\
		.set_trans(Tween.TRANS_BACK)\
		.set_ease(Tween.EASE_OUT)

func animar_entrada_botoes() -> void:
	if container_botoes == null:
		return

	var atraso: float = 0.2 # Atraso inicial para esperar o flash
	
	for botao in container_botoes.get_children():
		if botao is Control:
			var tween = create_tween().set_parallel(true)
			
			# Animação 1: Opacidade (0 -> 1)
			tween.tween_property(botao, "modulate:a", 1.0, 0.4)\
				.set_delay(atraso)\
				.set_trans(Tween.TRANS_CUBIC)\
				.set_ease(Tween.EASE_OUT)
				
			# Animação 2: Posição X (desliza de volta para a posição original)
			tween.tween_property(botao, "position:x", botao.position.x + 120.0, 0.5)\
				.set_delay(atraso)\
				.set_trans(Tween.TRANS_BACK)\
				.set_ease(Tween.EASE_OUT)
			
			atraso += 0.12

func tocar_efeito_flash() -> void:
	if flash_rect != null:
		flash_rect.visible = true
		flash_rect.modulate.a = 1.0
		var tween = create_tween()
		tween.tween_property(flash_rect, "modulate:a", 0.0, 0.8)\
			.set_trans(Tween.TRANS_EXPO)\
			.set_ease(Tween.EASE_OUT)
		await tween.finished
		flash_rect.visible = false

func _on_play_pressed() -> void:
	get_tree().change_scene_to_file("res://Assets/Scenes/UI/Interface/Save-sreen/save_screen.tscn")


func _on_option_pressed() -> void:
	get_tree().change_scene_to_file("res://Assets/Scenes/UI/Interface/Config-screen/config_screen.tscn")


func _on_quit_pressed() -> void:
	get_tree().quit()
