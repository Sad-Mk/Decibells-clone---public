extends Control

@onready var panel_tela_video: Panel = $"CanvasLayer/config-menu/tela-e-video/Panel-tela-video"
@onready var panel_audio: Panel = $"CanvasLayer/config-menu/audio/Panel-audio"
@onready var panel_controles: Panel = $"CanvasLayer/config-menu/controles/Panel-controles"
@onready var panel_acessibilidade: Panel = $"CanvasLayer/config-menu/acessibilidade/Panel-acessibilidade"
@onready var flash_rect: ColorRect = $Flash/FlashRect

func _ready() -> void:
	CursorManager.usar_cursor_menu()
	# MOUSE FILTER IGNORE: Impede que os ColorRects bloqueiem cliques de mouse no menu
	if flash_rect != null:
		flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flash_rect.visible = true
		flash_rect.modulate.a = 1.0
	
	panel_tela_video.visible = false
	panel_controles.visible = false
	panel_audio.visible = false
	panel_acessibilidade.visible = false
	
	# 1. Toca a transição de entrada do menu (Flash)
	tocar_efeito_flash()
	if SettingsManager.using_controller:
		SettingsManager.focus_first(self)

# Função auxiliar simples para animar a entrada do painel escolhido
func exibir_painel(painel_alvo: Panel) -> void:
	var lista_paineis = [panel_tela_video, panel_audio, panel_controles, panel_acessibilidade]
	
	# Esconde todos os outros painéis
	for p in lista_paineis:
		if p != painel_alvo:
			p.visible = false
	
	# Se o painel escolhido já estiver visível, não precisa animar de novo
	if painel_alvo.visible:
		return

	# Prepara o painel antes de mostrar
	painel_alvo.visible = true
	painel_alvo.modulate.a = 0.0 # Começa invisível
	
	# Pega a posição X original do painel
	var pos_x_original = painel_alvo.position.x
	painel_alvo.position.x += 40.0 # Desloca 40px para a direita
	
	# Anima transparência e posição ao mesmo tempo
	var tween = create_tween().set_parallel(true)
	
	# 1. Fade-in de opacidade (0 -> 1)
	tween.tween_property(painel_alvo, "modulate:a", 1.0, 0.25)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		
	# 2. Desliza suavemente de volta para a posição original
	tween.tween_property(painel_alvo, "position:x", pos_x_original, 0.25)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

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

#=====================================================================
#                          CONEXÕES TELA E VÍDEO
#=====================================================================


func _on_resolution_option_button_mouse_entered() -> void:
	CursorManager.usar_cursor_animado(CursorManager.cursor_OptBtn)
func _on_resolution_option_button_mouse_exited() -> void:
	CursorManager.usar_cursor_menu()



func _on_fps_option_button_mouse_entered() -> void:
	CursorManager.usar_cursor_animado(CursorManager.cursor_OptBtn)
func _on_fps_option_button_mouse_exited() -> void:
	CursorManager.usar_cursor_menu()



func _on_brightness_slider_drag_ended(value_changed: bool) -> void:
	CursorManager.usar_cursor_menu()
func _on_brightness_slider_drag_started() -> void:
	CursorManager.usar_cursor_animado(CursorManager.cursor_Sliders)
func _on_brightness_slider_mouse_entered() -> void:
	CursorManager.usar_cursor_animado(CursorManager.cursor_Sliders)
func _on_brightness_slider_mouse_exited() -> void:
	CursorManager.usar_cursor_menu()


#=====================================================================
#                          CONEXÕES ÁUDIO E VOLUME
#=====================================================================


func _on_h_slidermaster_mouse_entered() -> void:
	CursorManager.usar_cursor_animado(CursorManager.cursor_Sliders)
func _on_h_slidermaster_mouse_exited() -> void:
	CursorManager.usar_cursor_menu()


func _on_h_slidermusic_mouse_entered() -> void:
	CursorManager.usar_cursor_animado(CursorManager.cursor_Sliders)
func _on_h_slidermusic_mouse_exited() -> void:
	CursorManager.usar_cursor_menu()


func _on_h_sliderenemies_mouse_entered() -> void:
	CursorManager.usar_cursor_animado(CursorManager.cursor_Sliders)
func _on_h_sliderenemies_mouse_exited() -> void:
	CursorManager.usar_cursor_menu()


func _on_h_sliderweapons_mouse_entered() -> void:
	CursorManager.usar_cursor_animado(CursorManager.cursor_Sliders)
func _on_h_sliderweapons_mouse_exited() -> void:
	CursorManager.usar_cursor_menu()


func _on_h_slider_sfx_mouse_entered() -> void:
	CursorManager.usar_cursor_animado(CursorManager.cursor_Sliders)
func _on_h_slider_sfx_mouse_exited() -> void:
	CursorManager.usar_cursor_menu()


#=====================================================================
#                             CONEXÕES VOLTAR
#=====================================================================
func _on_voltar_pressed() -> void:
	get_tree().change_scene_to_file("res://Assets/Scenes/UI/Interface/Tela-inicial/initial_screen.tscn")


func _on_telaevideo_pressed() -> void:
	panel_tela_video.visible = true
	panel_controles.visible = false
	panel_audio.visible = false
	panel_acessibilidade.visible = false


func _on_audio_pressed() -> void:
	panel_tela_video.visible = false
	panel_controles.visible = false
	panel_audio.visible = true
	panel_acessibilidade.visible = false


func _on_controles_pressed() -> void:
	panel_tela_video.visible = false
	panel_controles.visible = true
	panel_audio.visible = false
	panel_acessibilidade.visible = false


func _on_acessibilidade_pressed() -> void:
	panel_tela_video.visible = false
	panel_controles.visible = false
	panel_audio.visible = false
	panel_acessibilidade.visible = true
