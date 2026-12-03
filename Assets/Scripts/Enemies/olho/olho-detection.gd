extends CharacterBody2D

var speed = 20
var player_chase = false
var player = null


func _physics_process(delta: float) -> void:
	if player_chase and player:
		var direction = (player.global_position - global_position).normalized()
		velocity = direction * speed
	else:
		velocity = Vector2.ZERO
	move_and_slide()
		
func _on_detectionarea_body_entered(body: Node2D) -> void:
	if body.is_in_group("Player"):
		player = body
		player_chase = true

func _on_detectionarea_body_exited(body: Node2D) -> void:
	if body == player:
		player = null
		player_chase = false
