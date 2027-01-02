extends SceneTree

# Bake the static 3D plank once, outside the native overlay lifecycle.
func _initialize() -> void:
	bake.call_deferred()

func bake() -> void:
	var sign := preload("res://render/class_sign.gd").new()
	root.add_child(sign)
	sign.setup()
	for i in 8:
		await RenderingServer.frame_post_draw
	var image := sign.get_texture().get_image()
	for y in range(18,118):
		for x in range(18,422):
			if image.get_pixel(x,y).a < .99:
				push_error("Incomplete wood surface")
				quit(1)
				return
	quit(image.save_png("res://render/class_sign.png"))
