extends Control

# Canvas isolado para que clip_contents recorte o mapa durante o zoom.
var minimap: Node = null

func _draw() -> void:
	if minimap != null and is_instance_valid(minimap):
		minimap.call("_draw_map_content", self)
