extends SceneTree

# The launcher reads Godot's own --verbose Vulkan list. A separate loader
# process can report the opposite adapter order on hybrid laptops.
func _initialize() -> void:
	quit()
