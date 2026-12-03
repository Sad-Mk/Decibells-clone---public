extends Control

@onready var animation_player: AnimationPlayer = $AnimationPlayer

# Caminho para a cena do Menu Principal
@export_file("*.tscn") var proxima_cena: String = "res://Assets/Scenes/UI/Interface/Tela-inicial/initial_screen.tscn"

var transicionando: bool = false

func _input(event: InputEvent) -> void:
	# Captura qualquer clique de mouse, tecla ou botão de controle ao ser pressionado
	if event.is_pressed() and not transicionando:
		iniciar_transicao()

func iniciar_transicao() -> void:
	transicionando = true
	
	animation_player.play("fade_out")
	await animation_player.animation_finished
	
	if proxima_cena != "":
		get_tree().change_scene_to_file(proxima_cena)


func _on_ready() -> void:
	CursorManager.usar_cursor_menu()
