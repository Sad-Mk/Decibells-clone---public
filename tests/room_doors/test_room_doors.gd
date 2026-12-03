extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(message)

func poses(room: Node) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for skeleton: Skeleton3D in room.get_node("Model").find_children("*", "Skeleton3D", true, false):
		for bone in skeleton.get_bone_count():
			result.append(skeleton.get_bone_global_pose(bone).origin)
	return result

func check_collisions(room: Room, blocked: bool) -> void:
	for door: Node in room.get_node("PhysicalDoors/Portas").get_children():
		var direction: int = {"North": 1, "South": 2, "East": 4, "West": 8}[str(door.name)]
		var expected: bool = blocked and (room.connections & direction) != 0
		for shape: CollisionShape3D in door.get_children():
			check(shape.disabled != expected, "%s: collision %s" % [room.name, door.name])

func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var cases: Array = JSON.parse_string(FileAccess.get_file_as_string("res://cases.json"))
	for test_case: Array in cases:
		var packed: PackedScene = load("res://" + str(test_case[0]))
		var room: Room = packed.instantiate()
		room.door_close_delay = 0.02
		var events := {"open": 0, "close": 0}
		room.abertura_iniciada.connect(func(): events.open += 1)
		room.fechamento_iniciado.connect(func(): events.close += 1)
		world.add_child(room)
		await process_frame
		await process_frame
		var opened := poses(room)
		check(opened.size() == int(test_case[1]), "%s: every door has a bone" % room.name)
		check(events.open == 0 and events.close == 0, "%s: silent initialization" % room.name)
		check_collisions(room, false)
		for player in room._door_animation_players:
			check(not player.is_playing(), "%s: open initialization is instant" % room.name)
			check(player.has_animation("portas_sala/abrindo") or player.has_animation("portas_sala/fechando"), "%s: at least one native door animation exists" % room.name)
			for action in ["portas_sala/abrindo", "portas_sala/fechando"]:
				if not player.has_animation(action):
					continue
				var animation: Animation = player.get_animation(action)
				var tracks: Dictionary = {}
				for track in animation.get_track_count():
					var key: String = "%s:%s" % [animation.track_get_type(track), animation.track_get_path(track)]
					check(not tracks.has(key), "%s: %s moves each bone property once" % [room.name, action])
					tracks[key] = true
		room.start_room()
		await create_timer(0.06).timeout
		check(room.state == Room.RoomState.ACTIVE, "%s: combat starts" % room.name)
		check(events.close == 1, "%s: close signal once" % room.name)
		check_collisions(room, true)
		for player in room._door_animation_players:
			check(player.is_playing(), "%s: closing plays" % room.name)
			player.advance(0.4)
		var midway := poses(room)
		for i in opened.size():
			check(midway[i].y > opened[i].y + 0.05, "%s: door %d moves during closing" % [room.name, i])
		var paused_pose := poses(room)
		paused = true
		await create_timer(0.04, true).timeout
		check(poses(room) == paused_pose, "%s: pause freezes the doors" % room.name)
		paused = false
		# A repeated lock must not rewind the animation or repeat its sound.
		var positions: Array[float] = []
		for player in room._door_animation_players:
			positions.append(player.current_animation_position)
		room.lock_doors()
		check(events.close == 1, "%s: repeated lock is silent" % room.name)
		for i in positions.size():
			check(is_equal_approx(room._door_animation_players[i].current_animation_position, positions[i]), "%s: repeated lock keeps playback" % room.name)
		for player in room._door_animation_players:
			player.advance(2.0)
		var closed := poses(room)
		for i in opened.size():
			check(is_equal_approx(closed[i].y - opened[i].y, 2.0), "%s: door %d has the full two-meter travel" % [room.name, i])
		# Both initializations and room resources must stay independent per instance.
		var other: Room = packed.instantiate()
		world.add_child(other)
		await process_frame
		await process_frame
		var other_open := poses(other)
		for i in opened.size():
			check(other_open[i].is_equal_approx(opened[i]), "%s: second instance starts open" % room.name)
		check(poses(room) == closed, "%s: second instance preserves first pose" % room.name)
		other.aplicar_progresso_salvo(true, true)
		check(other.state == Room.RoomState.CLEARED, "%s: cleared save restores" % room.name)
		check_collisions(other, false)
		check(poses(other) == other_open, "%s: cleared save keeps the visible doors open" % room.name)
		room.enemy_defeated()
		check(room.state == Room.RoomState.CLEARED, "%s: last enemy completes combat" % room.name)
		check(events.open == 1, "%s: clear opens once" % room.name)
		await process_frame
		check_collisions(room, false)
		for player in room._door_animation_players:
			check(player.is_playing(), "%s: opening plays" % room.name)
			player.advance(0.4)
		var opening := poses(room)
		for i in closed.size():
			check(opening[i].y < closed[i].y - 0.05, "%s: door %d moves during opening" % [room.name, i])
		for player in room._door_animation_players:
			player.advance(2.0)
		var reopened := poses(room)
		for i in opened.size():
			check(reopened[i].is_equal_approx(opened[i]), "%s: door %d returns to open pose" % [room.name, i])
		room.clear_room()
		check(events.open == 1, "%s: repeated clear is silent" % room.name)
		# Reverse an unfinished close without jumping straight to the closed pose.
		room.lock_doors()
		for player in room._door_animation_players:
			player.advance(0.4)
		var before_reverse := poses(room)
		room.unlock_doors()
		var after_reverse := poses(room)
		for i in before_reverse.size():
			check(absf(before_reverse[i].y - after_reverse[i].y) < 0.2, "%s: door %d reverses without a jump" % [room.name, i])
		# Deferred setup must preserve a lock already requested in this frame.
		var early: Room = packed.instantiate()
		world.add_child(early)
		early.lock_doors()
		await process_frame
		await process_frame
		check(early._doors_locked, "%s: deferred initialization preserves early lock" % room.name)
		check_collisions(early, true)
		early.queue_free()
		room.queue_free()
		other.queue_free()
		await process_frame
		for enemy in world.get_children():
			enemy.queue_free()
		await process_frame
	print("DOOR CHECKS: %d checks, %d failures, %d room variants" % [checks, failures, cases.size()])
	quit(1 if failures > 0 else 0)
