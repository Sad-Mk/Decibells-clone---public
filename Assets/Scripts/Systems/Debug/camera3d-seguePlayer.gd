extends Camera3D

@export var offset: Vector3 = Vector3(0, 10, 10)

var player: Node3D


func _ready():
	player = get_tree().get_first_node_in_group("Player3d")


func _process(_delta):

	if player == null:
		return

	global_position = player.global_position + offset
