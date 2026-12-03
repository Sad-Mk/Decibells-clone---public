extends CharacterBody2D

var SPEED = 1.0
const JUMP_VELOCITY = -400.0


func _physics_process(delta: float) -> void:

	# Movimento horizontal
	var direction_x := Input.get_axis("move_left", "move_right")

	# Movimento vertical
	var direction_y := Input.get_axis("move_top", "move_down")
	var direction := Vector2(direction_x, direction_y)
	
	#Run System
	
	if Input.is_action_pressed("run"):
		SPEED = 900.0
	else:
		SPEED = 300.0
	
	velocity = (direction * SPEED )/2
	move_and_slide()

	# girar conforme a direção do movimento
	if direction != Vector2.ZERO:
		rotation = direction.angle() - deg_to_rad(90)
