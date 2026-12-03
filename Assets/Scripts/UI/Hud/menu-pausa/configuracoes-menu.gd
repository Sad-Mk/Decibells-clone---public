extends Control

@onready var bloco_audio: VBoxContainer = $PainelConfig/BlocoAudio
@onready var bloco_video: VBoxContainer = $PainelConfig/BlocoVideo
@onready var bloco_acessibilidade: VBoxContainer = $PainelConfig/BlocoAcessibilidade
@onready var bloco_controles: VBoxContainer = $PainelConfig/BlocoControles



# Abre a interface de configurações
func abrir() -> void:
	show()
	$PainelConfig/BotaoVideo.grab_focus()


# Fecha a interface de configurações
func fechar() -> void:
	hide()
	var settings_button := get_node_or_null("../menu_screen/TextureRect/buttons/settings") as Button
	if is_instance_valid(settings_button) and settings_button.is_visible_in_tree():
		settings_button.grab_focus()


# Alterna entre aberto e fechado
func alternar() -> void:
	visible = not visible


# =========================================
# CURSOR - TELA E VIDEO
# =========================================

func _on_resolution_option_button_mouse_entered() -> void:
	CursorManager.usar_cursor_animado(
		CursorManager.cursor_OptBtn
	)

func _on_resolution_option_button_mouse_exited() -> void:
	CursorManager.usar_cursor_menu()

func _on_fps_option_button_mouse_entered() -> void:
	CursorManager.usar_cursor_animado(
		CursorManager.cursor_OptBtn
	)

func _on_fps_option_button_mouse_exited() -> void:
	CursorManager.usar_cursor_menu()

func _on_brightness_slider_mouse_entered() -> void:
	CursorManager.usar_cursor_animado(
		CursorManager.cursor_Sliders
	)

func _on_brightness_slider_mouse_exited() -> void:
	CursorManager.usar_cursor_menu()

func _on_brightness_slider_drag_started() -> void:
	CursorManager.usar_cursor_animado(
		CursorManager.cursor_Sliders
	)

func _on_brightness_slider_drag_ended(
	value_changed: bool
	) -> void:
	CursorManager.usar_cursor_menu()


func _on_botao_audio_pressed() -> void:
	bloco_video.hide()
	bloco_acessibilidade.hide()
	bloco_controles.hide()
	bloco_audio.show()


func _on_botao_video_pressed() -> void:
	bloco_video.show()
	bloco_audio.hide()
	bloco_acessibilidade.hide()
	bloco_controles.hide()


func _on_botao_acessibilidade_pressed() -> void:
	bloco_video.hide()
	bloco_audio.hide()
	bloco_controles.hide()
	bloco_acessibilidade.show()


func _on_botao_controles_pressed() -> void:
	bloco_video.hide()
	bloco_audio.hide()
	bloco_acessibilidade.hide()
	bloco_controles.show()
