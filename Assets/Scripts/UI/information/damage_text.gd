extends Control

var alvo: Node3D
var offset := Vector3(0.0, 2.5, 0.0)

#canfigura a saida
func configurar(dano_recebido: float, inimigo: Node3D) -> void:
	alvo = inimigo

	$Label.text = "-" + str(int(dano_recebido))

	_atualizar_posicao()

	$Timer.start()


func _process(_delta: float) -> void:
	if is_instance_valid(alvo):
		_atualizar_posicao()

#posiciona a msg de texto
func _atualizar_posicao() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()

	if camera == null:
		return

	var posicao_3d: Vector3 = alvo.global_position + offset

	position = camera.unproject_position(posicao_3d)

#apaga quand o tempo acaba
func _on_timer_timeout() -> void:
	queue_free()
