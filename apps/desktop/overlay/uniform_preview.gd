extends SubViewport

const Uniform := preload("res://render/uniform.gd")
const Portrait := preload("res://render/portrait.gd")
const Standing := preload("res://render/standing.gd")
const TILE := 256
var models := []
var pieces := []
var pants: ArrayMesh
var shirts: Array[ArrayMesh]
var outer_pants: ArrayMesh
var shoes: ArrayMesh
var yaw := 0.

# The seated mesh packs both legs, shoes, a cuff and one hand into "body".
# Keep the original atlas coordinates when isolating the garments for the grid.
func isolate_shoes(mesh: ArrayMesh) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var selected := PackedInt32Array()
	for i in range(0,indices.size(),3):
		var v := indices[i]
		if vertices[v].y < 2.4 and colors[v].to_html(false) != "955c36":
			selected.append_array(indices.slice(i,i+3))
	arrays[Mesh.ARRAY_INDEX] = selected
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result

func setup(study, grid: bool) -> void:
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	size = Vector2i(TILE*3,TILE*2) if grid else Vector2i(668,820)
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 8. if grid else 8.65
	camera.position = Vector3(0,0 if grid else 3.94,12)
	add_child(camera)
	var meshes: Dictionary = study.levels.get(study.LOD_FINE,study.levels[study.current_lod])[0]
	meshes = meshes.duplicate()
	pants = Standing.trousers(true)
	shirts = [Standing.shirt(true),Standing.shirt(false)]
	shoes = isolate_shoes(meshes.body)
	meshes.body = shoes
	meshes.shirt = shirts[0]
	if not grid:
		meshes.grip = Standing.hands()
		meshes.legs = pants
		outer_pants = Standing.trousers(false)
	for i in (6 if grid else 1):
		var model := Node3D.new()
		add_child(model)
		models.append(model)
		var nodes := {}
		var keys := ["shirt","collar","blouse","body"]
		if not grid:
			keys.append_array(["head","hair","eyes","buns","flower","grip","neck","legs"])
		var base := ShaderMaterial.new()
		base.shader = study.clay.shader
		base.set_shader_parameter("surface_data",study.clay.get_shader_parameter("surface_data"))
		for key in keys:
			var node := MeshInstance3D.new()
			node.mesh = meshes[key]
			node.material_override = base if key in ["body","eyes","legs"] else base.duplicate()
			nodes[key] = node
			model.add_child(node)
		for key in ["body","shirt","collar","grip","neck"]:
			if nodes.has(key):
				nodes[key].material_override.set_shader_parameter("use_baked",false)
		# The original shoes and their trim share an offset from the hip.
		# In the standing pose both sleeves stay fixed relative to the shirt.
		nodes.shirt_anchor = nodes.shirt
		nodes.body.position.z = -.80
		if not grid:
			nodes.legs.position.z = -.80
		nodes.shirt.material_override.set_shader_parameter("seamless_shirt",true)
		nodes.shirt.material_override.set_shader_parameter("arm_inverse",Transform3D.IDENTITY)
		nodes.shirt.material_override.set_shader_parameter("band_local",Transform3D.IDENTITY)
		if nodes.has("neck"):
			nodes.neck.material_override.set_shader_parameter("neck_skin",true)
		nodes.collar.material_override.set_shader_parameter("neckline",true)
		nodes.blouse.material_override = nodes.collar.material_override
		pieces.append(nodes)

# Collared shirts and bow blouses tuck in. Knits and jackets cover the waist.
func dress(nodes: Dictionary, cuts: Array, colors: Array) -> void:
	var tucked: bool = cuts[0] in [0,1]
	nodes.shirt.mesh = shirts[0 if tucked else 1]
	if nodes.has("legs"):
		nodes.legs.mesh = pants if tucked else outer_pants
	Uniform.apply(nodes,cuts,colors)

func show_student(cuts: Array, colors: Array, face: Dictionary) -> void:
	dress(pieces[0],cuts,colors)
	Portrait.apply(pieces[0],face)
	turn(yaw)

func turn(angle: float) -> void:
	yaw = wrapf(angle,-PI,PI)
	models[0].rotation.y = yaw
	render_target_update_mode = SubViewport.UPDATE_ONCE

func show_options(part: int, colors: Array, top: int) -> void:
	var center: Vector3 = [Vector3(0,3.14,0),Vector3(0,1.38,0),Vector3(0,.53,.22)][part]
	for i in models.size():
		var model: Node3D = models[i]
		model.visible = i < Uniform.STYLES[part].size()
		if not model.visible:
			continue
		var nodes: Dictionary = pieces[i]
		var cuts := [0,0,0]
		cuts[part] = i
		if part == 1 and Uniform.SETS.has(top):
			cuts[0] = top
		dress(nodes,cuts,colors)
		nodes.shirt.visible = part == 0
		nodes.body.visible = part != 0
		nodes.body.mesh = pants if part == 1 else shoes
		if part:
			nodes.collar.hide()
		var tile := Vector3((i%3-1)*4,2-floori(i/3.)*4,0)
		model.rotation = Vector3([.08,.13,.38][part],[-.15,-.30,-.62][part],0)
		model.scale = Vector3.ONE*[.98,1.45,1.38][part]
		model.position = tile-model.basis*center
	render_target_update_mode = SubViewport.UPDATE_ONCE
