extends Camera2D

const ROOM_SIZE = Vector2(1151, 640)

var player

func _ready():
	player = get_tree().get_first_node_in_group("Player")

func _process(delta):
	if player == null:
		return

	var room = Vector2i(
		floor(player.global_position.x / ROOM_SIZE.x),
		floor(player.global_position.y / ROOM_SIZE.y)
	)

	global_position = Vector2(
		room.x * ROOM_SIZE.x + ROOM_SIZE.x / 2,
		room.y * ROOM_SIZE.y + ROOM_SIZE.y / 2
	)
