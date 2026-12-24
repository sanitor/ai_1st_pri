extends SubViewport

const Portrait := preload("res://render/portrait.gd")
var models := []
var heads := []
var camera := Camera3D.new()

func setup(study, grid: bool) -> void:
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	size = Vector2i(600,400) if grid else Vector2i(640,640)
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 9.6 if grid else 4.75
	camera.position = Vector3(0,5.74,11)
	add_child(camera)
	var meshes: Dictionary = study.levels.get(study.LOD_FINE,study.levels[study.current_lod])[0]
	for i in (6 if grid else 1):
		var root := Node3D.new()
		if grid:
			root.position = Vector3((i%3-1)*4.8,(.5-floorf(i/3.))*4.8,0)
		add_child(root)
		models.append(root)
		var parts := {}
		for key in ["head","eyes","buns","hair","flower"]:
			var node := MeshInstance3D.new()
			node.name = key
			node.mesh = meshes[key]
			var mat := ShaderMaterial.new()
			mat.shader = study.clay.shader
			mat.set_shader_parameter("surface_data",study.clay.get_shader_parameter("surface_data"))
			mat.set_shader_parameter("use_baked",key not in ["flower","buns"])
			node.material_override = mat
			parts[key] = node
			root.add_child(node)
		heads.append(parts)

func display(looks: Array, warm: bool, yaw := 0., item := "") -> void:
	# One framing for the full range from braids to the tallest headband.
	var span := 5.55
	camera.position = Vector3(0,5.63,11)
	# Fit only the chosen mesh in each thumbnail. Layer 0 hides the head
	# surface while keeping its child accessories visible.
	if item == "pin":
		span = 1.16
		camera.position = Vector3(1.01,6.11,11)
	elif item == "mask":
		span = 3.17
		camera.position.y = 4.35
	elif item == "hair":
		span = 5.08
		camera.position.y = 5.39
	elif item == "glasses":
		span = 3.14
		camera.position.y = 4.73
	elif item == "headset":
		span = 4.72
		camera.position.y = 6.24
	camera.size = span*2. if models.size() > 1 else span
	for i in models.size():
		if models.size() > 1:
			models[i].position = Vector3((i%3-1)*span,(.5-floorf(i/3.))*span,0)
		models[i].visible = i < looks.size()
		if models[i].visible:
			heads[i].head.material_override.set_shader_parameter("warm_skin",warm)
			Portrait.apply(heads[i],looks[i])
			models[i].rotation.y = yaw
			heads[i].head.layers = 1
			if item:
				var parts: Dictionary = heads[i]
				parts.head.layers = 0
				parts.eyes.hide()
				if item != "hair":
					parts.hair.hide()
					parts.buns.hide()
	render_target_update_mode = SubViewport.UPDATE_ONCE

func rotate_preview(yaw: float) -> void:
	models[0].rotation.y = yaw
	render_target_update_mode = SubViewport.UPDATE_ONCE
