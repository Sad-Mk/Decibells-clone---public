extends Control

# Referência ao ColorRect branco de transição
@onready var flash_rect: ColorRect = $CanvasLayer/FlashRect

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	# MOUSE FILTER IGNORE: Impede que os ColorRects bloqueiem cliques de mouse no menu
	if flash_rect != null:
		flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flash_rect.visible = true
		flash_rect.modulate.a = 1.0
		
	# 1. Toca a transição de entrada do menu (Flash)
	tocar_efeito_flash()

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

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func _on_loadgame_pressed() -> void:
	get_tree().change_scene_to_file("res://Assets/Scenes/UI/Interface/Save-sreen/save_screen.tscn")

func _on_voltar_pressed() -> void:
	get_tree().change_scene_to_file("res://Assets/Scenes/UI/Interface/Tela-inicial/initial_screen.tscn")

func _on_newgame_pressed() -> void:
	var erro := SaveManager.abrir_partida()
	if erro != OK:
		push_error("Não foi possível abrir a partida: %s" % error_string(erro))
	
	
	
	
	
	
	
	
	
	
	
	
	
