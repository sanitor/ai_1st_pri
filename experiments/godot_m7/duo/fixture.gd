extends RefCounted

# Local coordinates in the common rest pose. +Z faces the camera.
const NAMES := ["Root", "Head", "Arm", "Forearm", "Palm"]
const LENGTH := 0.55
const SHOULDER := Vector3(-0.38, 0.62, 0.42)
const HEAD := Vector3(0, 1.12, 0)
const OFFSETS := [Vector3.ZERO, HEAD, SHOULDER, Vector3.RIGHT * LENGTH, Vector3.RIGHT * LENGTH]
const HAND_RADIUS := 0.09
const TIP := Vector3(0, -0.22, 0)
const CHEEK := Vector3(-0.26, -0.21, 0.33)

func rig() -> Skeleton3D:
	var sk := Skeleton3D.new()
	sk.name = "Skeleton3D"
	for i in NAMES.size():
		sk.add_bone(NAMES[i])
		sk.set_bone_parent(i, [-1, 0, 0, 2, 3][i])
		sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, OFFSETS[i]))
	sk.reset_bone_poses()
	return sk

# Build rigidly weighted boxes, including a sleeve on the arm bone.
func part(sk: Skeleton3D, id: String, color: Color, boxes: Array) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = id
	var mesh := ArrayMesh.new()
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var spread := PackedVector3Array()
	for item in boxes:
		var box := BoxMesh.new()
		box.size = item[2]
		var arrays := box.get_mesh_arrays()
		for index in arrays[Mesh.ARRAY_INDEX]:
			indices.append(vertices.size() + index)
		for vertex in arrays[Mesh.ARRAY_VERTEX]:
			vertices.append(vertex + item[1])
			bones.append_array([item[0], 0, 0, 0])
			weights.append_array([1.0, 0.0, 0.0, 0.0])
			if id == "Face":
				spread.append(Vector3.RIGHT * signf(item[1].x) * 0.1)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_INDEX] = indices
	data[Mesh.ARRAY_BONES] = bones
	data[Mesh.ARRAY_WEIGHTS] = weights
	var shapes: Array[Array] = []
	if id == "Face":
		mesh.add_blend_shape("EyeSpacing")
		mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
		var delta := []
		delta.resize(Mesh.ARRAY_MAX)
		delta[Mesh.ARRAY_VERTEX] = spread
		shapes.append(delta)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, shapes)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mesh.surface_set_material(0, mat)
	instance.mesh = mesh
	instance.skeleton = NodePath("..")
	instance.skin = Skin.new()
	for i in NAMES.size():
		instance.skin.add_named_bind(NAMES[i], sk.get_bone_global_rest(i).affine_inverse())
	return instance

func save_slot(node: MeshInstance3D) -> void:
	var packed := PackedScene.new()
	assert(packed.pack(node) == OK)
	assert(ResourceSaver.save(packed, "res://%s.tscn" % node.name) == OK)
	node.free()

func build() -> Node3D:
	var base := Node3D.new()
	var sk := rig()
	base.add_child(sk)
	sk.owner = base
	var body := part(sk, "Body", Color("e4bc94"), [
		[1, HEAD, Vector3(0.8, 0.7, 0.66)],
		[2, SHOULDER + Vector3.RIGHT * LENGTH/2, Vector3(LENGTH, 0.12, 0.12)],
		[3, SHOULDER + Vector3.RIGHT * LENGTH*1.5, Vector3(LENGTH, 0.12, 0.12)],
		[4, SHOULDER + Vector3.RIGHT * LENGTH*2, Vector3.ONE * HAND_RADIUS*2],
	])
	sk.add_child(body)
	body.owner = base
	for a in [true, false]:
		var suffix := "A" if a else "B"
		save_slot(part(sk, "Shirt" + suffix, Color("347991") if a else Color("984a45"), [
			[0, Vector3(0,0.35,0), Vector3(0.84,0.86,0.5)],
			[2, SHOULDER + Vector3.RIGHT*0.12, Vector3(0.32,0.19,0.19)],
		]))
		save_slot(part(sk, "Hair" + suffix, Color("473731") if a else Color("927252"), [
			[1, HEAD + Vector3(0,0.33,0), Vector3(0.88,0.18 if a else 0.29,0.72)],
		]))
	save_slot(part(sk, "Face", Color("211f20"), [
		[1, HEAD + Vector3(-0.1,0,0.34), Vector3(0.05,0.08,0.02)],
		[1, HEAD + Vector3(0.1,0,0.34), Vector3(0.05,0.08,0.02)],
	]))
	var doc := GLTFDocument.new()
	var out := GLTFState.new()
	assert(doc.append_from_scene(base, out) == OK)
	var bytes := doc.generate_buffer(out)
	assert(bytes.size() > 0)
	base.free()
	var input := GLTFState.new()
	assert(doc.append_from_buffer(bytes, "", input) == OK)
	var model := doc.generate_scene(input) as Node3D
	var imported := model.find_child("Skeleton3D") as Skeleton3D
	assert(imported != null and imported.get_bone_count() == NAMES.size())
	for i in NAMES.size():
		var index := imported.find_bone(NAMES[i])
		assert(index >= 0 and imported.get_bone_rest(index).origin.is_equal_approx(OFFSETS[i]))
	var skin := model.find_child("Body") as MeshInstance3D
	assert(skin != null and skin.skin != null and skin.get_node(skin.skeleton) == imported)
	print("PASS GLB roundtrip bytes=", bytes.size(), " bones=", imported.get_bone_count())
	return model
