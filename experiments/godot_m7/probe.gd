extends SceneTree

# Run inside a temporary project with unmodified Configura scripts.
# A single weighted triangle is enough to exercise the resource boundaries.
func make_part(id: String, morph: bool) -> void:
	var mesh := ArrayMesh.new()
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	data[Mesh.ARRAY_BONES] = PackedInt32Array([0,0,0,0, 0,0,0,0, 0,0,0,0])
	data[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array([1,0,0,0, 1,0,0,0, 1,0,0,0])
	var shapes: Array[Array] = []
	if morph:
		mesh.add_blend_shape("EyeSpacing")
		var delta := []
		delta.resize(Mesh.ARRAY_MAX)
		delta[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT * 0.1, Vector3.ZERO])
		shapes.append(delta)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, shapes)
	var part := MeshInstance3D.new()
	part.name = id
	part.mesh = mesh
	part.skin = Skin.new()
	part.skin.add_bind(0, Transform3D.IDENTITY)
	part.skeleton = NodePath("..")
	var scene := PackedScene.new()
	assert(scene.pack(part) == OK)
	assert(ResourceSaver.save(scene, "res://%s.tscn" % id) == OK)
	part.free()


func motion() -> AnimationLibrary:
	var clip := Animation.new()
	var track := clip.add_track(Animation.TYPE_ROTATION_3D)
	clip.track_set_path(track, NodePath("Skeleton3D:UpperArm"))
	clip.rotation_track_insert_key(track, 0, Quaternion.IDENTITY)
	clip.rotation_track_insert_key(track, 1, Quaternion(Vector3.RIGHT, PI / 2))
	var library := AnimationLibrary.new()
	library.add_animation("raise", clip)
	return library


func spawn(config: CharacterConfig, library: AnimationLibrary, hair: String, spacing: float) -> Node3D:
	var seat := Node3D.new()
	root.add_child(seat)
	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	skeleton.add_bone("UpperArm")
	seat.add_child(skeleton)
	skeleton.owner = seat
	var player := AnimationPlayer.new()
	player.name = "Player"
	player.add_animation_library("", library)
	seat.add_child(player)
	var state := CharacterState.from_config(config)
	state.active_meshes.assign(["res://Shirt_A.tscn", "res://Face.tscn", "res://%s.tscn" % hair])
	state.record("eyes", spacing)
	CharacterStateApplier.apply(state, config, seat)
	seat.set_meta("look", state)
	player.play("raise")
	return seat


func _initialize() -> void:
	call_deferred("check")


# Isolate the preview swap routine without showing the upstream editor.
# This uses private fields for diagnosis only, not as an application API.
func preview_swap() -> void:
	var manager := CreatorManager.new()
	var seat := Node3D.new()
	root.add_child(seat)
	seat.add_child(manager)
	manager._character_root = seat
	manager._character_skeleton.add_bone("UpperArm")
	seat.add_child(manager._character_skeleton)
	manager._ui = Control.new()
	seat.add_child(manager._ui)
	manager._current_state = CharacterState.new()
	var shirt := MeshSwapOption.new()
	shirt.resource_name = "shirt"
	shirt.group = "Shirt"
	for id in ["Shirt_A", "Shirt_B"]:
		var choice := MeshSwapChoice.new()
		choice.file_path = "res://%s.tscn" % id
		shirt.choices.append(choice)
	manager._option_map["shirt"] = shirt
	manager.apply_option("shirt", 0)
	manager.apply_option("shirt", 1)
	assert(manager._character_skeleton.get_child_count() == 1)
	assert(manager._character_skeleton.has_node("Shirt_B"))
	print("PASS preview manager replaced shirt A with B")


func check() -> void:
	for id in ["Shirt_A", "Shirt_B", "Face", "Hair_A", "Hair_B"]:
		make_part(id, id == "Face")
	preview_swap()
	var config := CharacterConfig.new()
	var eyes := BlendshapeOption.new()
	eyes.resource_name = "eyes"
	eyes.blend_shape_name = "EyeSpacing"
	config.options.append(eyes)
	var library := motion()
	var a := spawn(config, library, "Hair_A", 0.25)
	var b := spawn(config, library, "Hair_B", 0.75)
	var sa: Skeleton3D = a.get_node("Skeleton3D")
	var sb: Skeleton3D = b.get_node("Skeleton3D")
	var pa: AnimationPlayer = a.get_node("Player")
	var pb: AnimationPlayer = b.get_node("Player")
	pa.seek(0.25, true)
	pb.seek(0.75, true)
	assert(pa.get_animation("raise") == pb.get_animation("raise"))
	assert(is_equal_approx(sa.get_bone_pose_rotation(0).get_angle(), PI/8))
	assert(is_equal_approx(sb.get_bone_pose_rotation(0).get_angle(), 3*PI/8))
	assert(sa.has_node("Hair_A") and not sa.has_node("Hair_B"))
	assert(sb.has_node("Hair_B") and not sb.has_node("Hair_A"))
	assert(sa.get_node("Shirt_A").mesh == sb.get_node("Shirt_A").mesh)
	assert(is_equal_approx(sa.get_node("Face").get_blend_shape_value(0), 0.25))
	assert(is_equal_approx(sb.get_node("Face").get_blend_shape_value(0), 0.75))
	print("PASS shared clip, independent bone poses, shared shirt mesh, separate hair and face weights")
	var state: CharacterState = a.get_meta("look")
	state.active_meshes[0] = "res://Shirt_B.tscn"
	var before := sa.get_child_count()
	CharacterStateApplier.apply(state, config, a)
	print("OBSERVE reapply children=", before, " -> ", sa.get_child_count(), " old_shirt=", sa.has_node("Shirt_A"))
	# Rebuild only the interchangeable layer, keeping skeleton and player alive.
	for iteration in 10:
		for part in sa.get_children():
			if part is MeshInstance3D:
				part.free()
		state.active_meshes[0] = "res://Shirt_A.tscn" if iteration % 2 == 0 else "res://Shirt_B.tscn"
		CharacterStateApplier.apply(state, config, a)
		assert(sa.get_child_count() == 3)
	assert(sa.has_node("Shirt_B") and not sa.has_node("Shirt_A"))
	assert(sb.has_node("Shirt_A") and not sb.has_node("Shirt_B"))
	assert(is_equal_approx(pa.current_animation_position, 0.25))
	assert(is_equal_approx(sa.get_node("Face").get_blend_shape_value(0), 0.25))
	print("PASS 10 controlled rebuilds, stable part count and playback position")
	quit()
